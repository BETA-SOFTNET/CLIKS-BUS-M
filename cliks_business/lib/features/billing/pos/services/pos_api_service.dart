import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/api_client.dart';
import '../../../../core/network/cliks_auth_service.dart';
import '../../../../core/network/token_service.dart';

typedef PosTokenResolver = Future<String?> Function(String? accountEmail);
typedef PosTokenRefresher = Future<String?> Function(String? accountEmail);

class PosApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const PosApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;

  @override
  String toString() =>
      'PosApiException(status: $statusCode, code: $errorCode, message: $message)';
}

/// Dedicated HTTP client for Books -> POS Billing endpoints.
///
/// Guarantees:
/// - Single-flight SSO lock (`POST /auth/sso`) per account.
/// - Fresh `Authorization: Bearer <token>` and `x-branch-id` per request.
/// - Handles HTTP `401 Unauthorized` via single-flight refresh/SSO retry (max 1).
class PosApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );
  static const String bnxAuthBaseUrl = 'https://api.bnxmail.com';

  final String baseUrl;
  final http.Client _client;
  final bool _hasCustomClient;
  final PosTokenResolver? _customTokenResolver;
  final PosTokenRefresher? _customTokenRefresher;
  final PosTokenResolver? _customBnxTokenResolver;
  final Duration timeout;

  static final Map<String, Future<String?>> _inFlightSso = {};
  static final Map<String, Future<String?>> _inFlightRefresh = {};
  static final Map<String, String> _memoryCliksTokens = {};
  static int _authGeneration = 0;

  PosApiService({
    String? baseUrl,
    http.Client? client,
    PosTokenResolver? tokenResolver,
    PosTokenRefresher? tokenRefresher,
    PosTokenResolver? bnxTokenResolver,
    this.timeout = const Duration(seconds: 25),
  })  : baseUrl = _normalizeBaseUrl(baseUrl ?? defaultBaseUrl),
        _hasCustomClient = client != null,
        _client = client ?? http.Client(),
        _customTokenResolver = tokenResolver,
        _customTokenRefresher = tokenRefresher,
        _customBnxTokenResolver = bnxTokenResolver;

  bool get _useCentralAuth =>
      _customTokenResolver == null &&
      _customTokenRefresher == null &&
      _customBnxTokenResolver == null &&
      !_hasCustomClient;

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return defaultBaseUrl;
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  static String normalizeBearerToken(String? rawToken) {
    var t = (rawToken ?? '').trim();
    if (t.toLowerCase().startsWith('bearer ')) {
      t = t.substring(7).trim();
    }
    return t;
  }

  static bool isJwtExpired(
    String token, {
    Duration skew = const Duration(seconds: 30),
  }) {
    final clean = normalizeBearerToken(token);
    final parts = clean.split('.');
    if (parts.length != 3) return false;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final payload = json.decode(utf8.decode(base64Url.decode(normalized)));
      if (payload is Map && payload['exp'] is num) {
        final expSeconds = (payload['exp'] as num).toInt();
        final expTime = DateTime.fromMillisecondsSinceEpoch(
          expSeconds * 1000,
          isUtc: true,
        );
        return DateTime.now().toUtc().add(skew).isAfter(expTime);
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  static Future<void> invalidateAuthCache([String? accountEmail]) async {
    _authGeneration++;
    final clean = (accountEmail ?? '').trim().toLowerCase();
    if (clean.isNotEmpty && clean != 'loading') {
      _inFlightSso.remove(clean);
      _inFlightRefresh.remove(clean);
      _memoryCliksTokens.remove(clean);
      ApiClient.invalidateCliksToken(clean);
      await CliksAuthService.instance.clearCliksSession(clean);
    } else {
      _inFlightSso.clear();
      _inFlightRefresh.clear();
      _memoryCliksTokens.clear();
      ApiClient.invalidateCliksToken();
      await CliksAuthService.instance.clearCliksSession();
    }
  }

  Future<String> _resolveLockKey(String? accountEmail) async {
    var normalized = (accountEmail ?? '').trim().toLowerCase();
    if (normalized.isEmpty || normalized == 'loading') {
      normalized =
          (await TokenService.getUserEmail() ?? '').trim().toLowerCase();
    }
    return normalized.isEmpty ? '__default__' : normalized;
  }

  Future<String?> _readStoredBnxToken(String lockKey) async {
    if (_customBnxTokenResolver != null) {
      final raw = await _customBnxTokenResolver(
        lockKey == '__default__' ? null : lockKey,
      );
      final clean = normalizeBearerToken(raw);
      return clean.isEmpty ? null : clean;
    }
    if (lockKey != '__default__') {
      final perAccount = normalizeBearerToken(
        await TokenService.getTokenForAccount(lockKey),
      );
      if (perAccount.isNotEmpty) return perAccount;
    }
    final active = normalizeBearerToken(await TokenService.getAccessToken());
    return active.isEmpty ? null : active;
  }

  Future<String?> _exchangeBnxForCliksToken(
    String lockKey,
    String bnxToken,
    int capturedGen,
  ) async {
    final endpoints = <String>[
      '$baseUrl/auth/sso',
      if (baseUrl != defaultBaseUrl) '$defaultBaseUrl/auth/sso',
    ];
    for (final url in endpoints) {
      try {
        debugPrint('[POS API SSO] POST $url (bnxToken exchange)');
        final res = await _client
            .post(
              Uri.parse(url),
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: jsonEncode({
                'bnxToken': bnxToken,
                'appType': CliksAuthService.appType,
              }),
            )
            .timeout(timeout);
        if (res.statusCode >= 200 && res.statusCode < 300 && res.body.isNotEmpty) {
          final decoded = jsonDecode(res.body);
          if (decoded is Map) {
            final data = decoded['data'];
            final rawToken = (data is Map
                    ? (data['accessToken'] ??
                        data['access_token'] ??
                        data['token'])
                    : (decoded['accessToken'] ??
                        decoded['access_token'] ??
                        decoded['token']))
                ?.toString();
            final rawRefresh = (data is Map
                    ? (data['refreshToken'] ?? data['refresh_token'])
                    : (decoded['refreshToken'] ?? decoded['refresh_token']))
                ?.toString();
            final rawUser = data is Map && data['user'] is Map
                ? Map<String, dynamic>.from(data['user'] as Map)
                : null;
            final clean = normalizeBearerToken(rawToken);
            if (clean.isNotEmpty) {
              if (_authGeneration == capturedGen) {
                _memoryCliksTokens[lockKey] = clean;
                if (TokenService.isValidJwt(clean)) {
                  await TokenService.saveCliksSession(
                    accessToken: clean,
                    refreshToken: rawRefresh,
                    user: rawUser,
                    email: lockKey == '__default__' ? null : lockKey,
                  );
                }
              }
              return clean;
            }
          }
        }
      } catch (e) {
        debugPrint('[POS API SSO] Exchange error ($url): $e');
      }
    }
    return null;
  }

  Future<String?> _ensureSsoToken(String lockKey, {bool force = false}) async {
    final activeSso = _inFlightSso[lockKey];
    if (activeSso != null) {
      return await activeSso;
    }

    if (!force) {
      final mem = _memoryCliksTokens[lockKey];
      if (mem != null && mem.isNotEmpty && !isJwtExpired(mem)) {
        return mem;
      }
      final persisted = normalizeBearerToken(
        lockKey == '__default__'
            ? await TokenService.getCliksAccessToken()
            : await TokenService.getCliksAccessToken(lockKey),
      );
      if (persisted.isNotEmpty && !isJwtExpired(persisted)) {
        _memoryCliksTokens[lockKey] = persisted;
        return persisted;
      }
    }

    final capturedGen = _authGeneration;
    final completer = Completer<String?>();
    _inFlightSso[lockKey] = completer.future;

    () async {
      try {
        final bnxToken = await _readStoredBnxToken(lockKey);
        if (bnxToken == null || bnxToken.isEmpty) {
          completer.complete(null);
          return;
        }
        final exchanged =
            await _exchangeBnxForCliksToken(lockKey, bnxToken, capturedGen);
        completer.complete(exchanged);
      } catch (e) {
        completer.complete(null);
      } finally {
        if (identical(_inFlightSso[lockKey], completer.future)) {
          _inFlightSso.remove(lockKey);
        }
      }
    }();

    return await completer.future;
  }

  Future<String?> _resolveToken(String? accountEmail) async {
    if (_customTokenResolver != null) {
      final raw = await _customTokenResolver(accountEmail);
      final clean = normalizeBearerToken(raw);
      return clean.isEmpty ? null : clean;
    }
    if (_useCentralAuth) {
      return CliksAuthService.instance.ensureValidCliksToken(
        accountEmail: accountEmail,
      );
    }
    final lockKey = await _resolveLockKey(accountEmail);
    final ssoToken = await _ensureSsoToken(lockKey);
    if (ssoToken != null && ssoToken.isNotEmpty) return ssoToken;
    return null;
  }

  Future<String?> _refreshToken(String? accountEmail) async {
    if (_useCentralAuth && _customTokenRefresher == null) {
      return CliksAuthService.instance.refreshCliksSession(
        accountEmail: accountEmail,
      );
    }
    final lockKey = await _resolveLockKey(accountEmail);
    final existing = _inFlightRefresh[lockKey];
    if (existing != null) {
      return await existing;
    }

    final completer = Completer<String?>();
    _inFlightRefresh[lockKey] = completer.future;

    () async {
      try {
        if (_customTokenRefresher != null) {
          final refreshed = await _customTokenRefresher(accountEmail);
          final clean = normalizeBearerToken(refreshed);
          completer.complete(clean.isEmpty ? null : clean);
          return;
        }

        _memoryCliksTokens.remove(lockKey);
        final emailArg = lockKey == '__default__' ? null : lockKey;
        ApiClient.invalidateCliksToken(emailArg);
        await TokenService.clearCliksAccessToken(emailArg);

        var refreshed = await _ensureSsoToken(lockKey, force: true);
        if (refreshed != null && refreshed.isNotEmpty) {
          completer.complete(refreshed);
          return;
        }

        final refreshTok = await TokenService.getRefreshToken();
        if (refreshTok != null && refreshTok.trim().isNotEmpty) {
          final res = await _client
              .post(
                Uri.parse('$bnxAuthBaseUrl/api/auth/refresh'),
                headers: const {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
                body: jsonEncode({'refreshToken': refreshTok.trim()}),
              )
              .timeout(timeout);
          if (res.statusCode >= 200 && res.statusCode < 300) {
            final decoded = jsonDecode(res.body);
            final data = decoded is Map && decoded['data'] is Map
                ? decoded['data'] as Map
                : decoded;
            final newBnx = normalizeBearerToken(
              (data is Map
                      ? (data['accessToken'] ??
                          data['access_token'] ??
                          data['token'])
                      : null)
                  ?.toString(),
            );
            final newRefresh = (data is Map
                        ? (data['refreshToken'] ?? data['refresh_token'])
                        : null)
                    ?.toString() ??
                refreshTok.trim();
            if (newBnx.isNotEmpty) {
              await TokenService.saveTokens(
                accessToken: newBnx,
                refreshToken: newRefresh,
              );
              refreshed = await _ensureSsoToken(lockKey, force: true);
            }
          }
        }
        completer.complete(refreshed);
      } catch (_) {
        completer.complete(null);
      } finally {
        if (identical(_inFlightRefresh[lockKey], completer.future)) {
          _inFlightRefresh.remove(lockKey);
        }
      }
    }();

    return await completer.future;
  }

  static String? sanitizeBranchId(String? branchId) {
    final raw = (branchId ?? '').trim();
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    if (lower == 'all' ||
        lower == 'all showrooms' ||
        lower.startsWith('all showrooms') ||
        lower == 'none' ||
        lower == 'null') {
      return null;
    }
    return raw;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParams]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$cleanPath');
    if (queryParams == null || queryParams.isEmpty) return uri;
    final filtered = <String, String>{};
    queryParams.forEach((k, v) {
      if (v.trim().isNotEmpty) filtered[k] = v.trim();
    });
    if (filtered.isEmpty) return uri;
    return uri.replace(queryParameters: {...uri.queryParameters, ...filtered});
  }

  Future<Map<String, String>> _buildHeaders({
    required String token,
    String? branchId,
  }) async {
    final cleanBranch = sanitizeBranchId(branchId);
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'x-branch-id': ?cleanBranch,
    };
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParams,
    Map<String, String>? queryParameters,
    String? branchId,
    String? accountEmail,
    bool unwrapData = true,
  }) =>
      _send(
        'GET',
        path,
        queryParams: queryParameters ?? queryParams,
        branchId: branchId,
        accountEmail: accountEmail,
        unwrapData: unwrapData,
      );

  Future<dynamic> post(
    String path, {
    dynamic body,
    Map<String, String>? queryParams,
    Map<String, String>? queryParameters,
    String? branchId,
    String? accountEmail,
    bool unwrapData = true,
  }) =>
      _send(
        'POST',
        path,
        body: body,
        queryParams: queryParameters ?? queryParams,
        branchId: branchId,
        accountEmail: accountEmail,
        unwrapData: unwrapData,
      );

  Future<dynamic> put(
    String path, {
    dynamic body,
    Map<String, String>? queryParams,
    Map<String, String>? queryParameters,
    String? branchId,
    String? accountEmail,
    bool unwrapData = true,
  }) =>
      _send(
        'PUT',
        path,
        body: body,
        queryParams: queryParameters ?? queryParams,
        branchId: branchId,
        accountEmail: accountEmail,
        unwrapData: unwrapData,
      );

  Future<dynamic> patch(
    String path, {
    dynamic body,
    Map<String, String>? queryParams,
    Map<String, String>? queryParameters,
    String? branchId,
    String? accountEmail,
    bool unwrapData = true,
  }) =>
      _send(
        'PATCH',
        path,
        body: body,
        queryParams: queryParameters ?? queryParams,
        branchId: branchId,
        accountEmail: accountEmail,
        unwrapData: unwrapData,
      );

  Future<dynamic> delete(
    String path, {
    dynamic body,
    Map<String, String>? queryParams,
    Map<String, String>? queryParameters,
    String? branchId,
    String? accountEmail,
    bool unwrapData = true,
  }) =>
      _send(
        'DELETE',
        path,
        body: body,
        queryParams: queryParameters ?? queryParams,
        branchId: branchId,
        accountEmail: accountEmail,
        unwrapData: unwrapData,
      );

  Future<dynamic> _send(
    String method,
    String path, {
    dynamic body,
    Map<String, String>? queryParams,
    String? branchId,
    String? accountEmail,
    bool unwrapData = true,
    bool isRetry = false,
    String? overrideToken,
  }) async {
    final uri = _buildUri(path, queryParams);
    var token = overrideToken ?? await _resolveToken(accountEmail);
    if (token == null || token.isEmpty || isJwtExpired(token)) {
      if (!isRetry) {
        token = await _refreshToken(accountEmail);
      }
    }
    if (token == null || token.isEmpty) {
      throw const PosApiException(
        statusCode: 401,
        message: 'Session expired. Please sign in again to access POS.',
        errorCode: 'UNAUTHORIZED',
      );
    }

    final headers = await _buildHeaders(token: token, branchId: branchId);
    final encodedBody = body == null ? null : jsonEncode(body);
    final sw = Stopwatch()..start();
    debugPrint('[POS API REQUEST] $method $uri (branch: ${headers['x-branch-id'] ?? 'default'})');

    late http.Response res;
    try {
      switch (method) {
        case 'GET':
          res = await _client.get(uri, headers: headers).timeout(timeout);
          break;
        case 'POST':
          res = await _client
              .post(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        case 'PUT':
          res = await _client
              .put(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        case 'PATCH':
          res = await _client
              .patch(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        case 'DELETE':
          res = await _client
              .delete(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        default:
          throw UnsupportedError('Unsupported HTTP method: $method');
      }
    } on TimeoutException {
      throw const PosApiException(
        statusCode: 408,
        message: 'POS request timed out. Please try again.',
        errorCode: 'TIMEOUT',
      );
    } on SocketException catch (e) {
      throw PosApiException(
        statusCode: 0,
        message: 'Network error: ${e.message}',
        errorCode: 'NETWORK_ERROR',
      );
    }

    debugPrint(
      '[POS API RESPONSE] $method $uri | Status: ${res.statusCode} | ${sw.elapsedMilliseconds}ms',
    );

    if (res.statusCode == 401 && !isRetry) {
      final refreshed = await _refreshToken(accountEmail);
      if (refreshed != null && refreshed.isNotEmpty) {
        return _send(
          method,
          path,
          body: body,
          queryParams: queryParams,
          branchId: branchId,
          accountEmail: accountEmail,
          unwrapData: unwrapData,
          isRetry: true,
          overrideToken: refreshed,
        );
      }
      throw const PosApiException(
        statusCode: 401,
        message: 'Session expired. Please sign in again.',
        errorCode: 'UNAUTHORIZED',
      );
    }

    dynamic decoded;
    if (res.body.isNotEmpty) {
      try {
        decoded = jsonDecode(res.body);
      } catch (_) {
        decoded = res.body;
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (decoded is Map && decoded['success'] == false) {
        throw PosApiException(
          statusCode: res.statusCode,
          message: decoded['message']?.toString() ?? 'POS request failed.',
          errorCode: decoded['error']?.toString(),
        );
      }
      if (unwrapData && decoded is Map && decoded.containsKey('data')) {
        return decoded['data'];
      }
      return decoded;
    }

    String msg = 'Request failed (${res.statusCode})';
    String? errCode;
    if (decoded is Map) {
      msg = (decoded['message'] ?? decoded['error'] ?? msg).toString();
      errCode = decoded['error']?.toString();
    }
    throw PosApiException(
      statusCode: res.statusCode,
      message: msg,
      errorCode: errCode,
    );
  }
}

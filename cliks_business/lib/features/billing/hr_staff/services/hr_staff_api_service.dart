import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/api_client.dart';
import '../../../../core/network/token_service.dart';

typedef HrStaffTokenResolver = Future<String?> Function(String? accountEmail);
typedef HrStaffTokenRefresher = Future<String?> Function(String? accountEmail);

class HrStaffApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const HrStaffApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;

  @override
  String toString() =>
      'HrStaffApiException(status: $statusCode, code: $errorCode, message: $message)';
}

/// Dedicated HTTP client for Books -> HR endpoints (`books_hr_api_documentation.md`).
///
/// Guarantees:
/// - Resolves fresh `Authorization: Bearer <token>` and `x-branch-id` per request.
/// - Proactively refreshes expired JWTs and handles HTTP `401 Unauthorized`
///   via single-flight refresh/SSO lock (concurrent 401s share one refresh)
///   with at most one retry per request.
/// - Clears stale Cliks auth state cleanly when refresh/SSO fails.
class HrStaffApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );
  static const String bnxAuthBaseUrl = 'https://api.bnxmail.com';

  final String baseUrl;
  final http.Client _client;
  final HrStaffTokenResolver? _customTokenResolver;
  final HrStaffTokenRefresher? _customTokenRefresher;
  final Duration timeout;

  static final Map<String, Future<String?>> _inFlightSso = {};
  static final Map<String, Future<String?>> _inFlightRefresh = {};

  HrStaffApiService({
    String? baseUrl,
    http.Client? client,
    HrStaffTokenResolver? tokenResolver,
    HrStaffTokenRefresher? tokenRefresher,
    this.timeout = const Duration(seconds: 25),
  })  : baseUrl = _normalizeBaseUrl(baseUrl ?? defaultBaseUrl),
        _client = client ?? http.Client(),
        _customTokenResolver = tokenResolver,
        _customTokenRefresher = tokenRefresher;

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return defaultBaseUrl;
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  /// Strips an accidental leading `Bearer ` prefix and trims whitespace.
  static String normalizeBearerToken(String? rawToken) {
    var t = (rawToken ?? '').trim();
    if (t.toLowerCase().startsWith('bearer ')) {
      t = t.substring(7).trim();
    }
    return t;
  }

  /// Checks whether a JWT's `exp` claim is expired (with 30s clock skew buffer).
  /// Non-JWT tokens return `false` so callers rely on server 401 checks.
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

  /// Clears in-memory and persisted Cliks SSO state for [accountEmail] (or all).
  static Future<void> invalidateAuthCache([String? accountEmail]) async {
    final clean = (accountEmail ?? '').trim().toLowerCase();
    if (clean.isNotEmpty && clean != 'loading') {
      _inFlightSso.remove(clean);
      _inFlightRefresh.remove(clean);
      ApiClient.invalidateCliksToken(clean);
      await TokenService.clearCliksAccessToken(clean);
    } else {
      _inFlightSso.clear();
      _inFlightRefresh.clear();
      ApiClient.invalidateCliksToken();
      await TokenService.clearCliksAccessToken();
    }
  }

  Future<String?> _exchangeBnxForCliksToken(
    String emailKey,
    String bnxToken,
  ) async {
    final endpoints = <String>[
      '$baseUrl/auth/sso',
      if (baseUrl != defaultBaseUrl) '$defaultBaseUrl/auth/sso',
      'https://cliks.beta-softnet.com/api/v1/auth/sso',
    ];
    for (final url in endpoints) {
      try {
        debugPrint('[HR API SSO] POST $url (bnxToken exchange)');
        final res = await _client
            .post(
              Uri.parse(url),
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: json.encode({'bnxToken': bnxToken}),
            )
            .timeout(const Duration(seconds: 10));
        debugPrint('[HR API SSO] POST $url | Status: ${res.statusCode}');
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final decoded = json.decode(res.body);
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
            final clean = normalizeBearerToken(rawToken);
            if (TokenService.isValidJwt(clean)) {
              if (emailKey.isNotEmpty) {
                await TokenService.saveCliksAccessToken(clean, emailKey);
              } else {
                await TokenService.saveCliksAccessToken(clean);
              }
              return clean;
            }
          }
        }
      } catch (e) {
        debugPrint('[HR API SSO] Exchange error on $url: $e');
      }
    }
    return null;
  }

  Future<String?> _refreshBnxTokenAndExchange(String emailKey) async {
    final refresh = await TokenService.getRefreshToken();
    if (refresh == null || refresh.trim().isEmpty) {
      return null;
    }
    try {
      final refreshUri = Uri.parse('$bnxAuthBaseUrl/api/auth/refresh');
      debugPrint('[HR API AUTH] POST $refreshUri (refreshing session)');
      final res = await _client
          .post(
            refreshUri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: json.encode({'refreshToken': refresh.trim()}),
          )
          .timeout(const Duration(seconds: 10));
      debugPrint('[HR API AUTH] POST $refreshUri | Status: ${res.statusCode}');
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = json.decode(res.body);
        if (decoded is Map) {
          final data = decoded['data'] is Map ? decoded['data'] as Map : decoded;
          final newAccess = normalizeBearerToken(
            (data['accessToken'] ?? data['access_token'])?.toString(),
          );
          final newRefresh =
              (data['refreshToken'] ?? data['refresh_token'])?.toString() ??
                  refresh.trim();
          if (newAccess.isNotEmpty) {
            await TokenService.saveTokens(
              accessToken: newAccess,
              refreshToken: newRefresh,
            );
            return await _exchangeBnxForCliksToken(emailKey, newAccess);
          }
        }
      }
    } catch (e) {
      debugPrint('[HR API AUTH] Refresh error: $e');
    }
    return null;
  }

  Future<String?> _resolveToken(String? accountEmail) async {
    if (_customTokenResolver != null) {
      final resolved = normalizeBearerToken(
        await _customTokenResolver(accountEmail),
      );
      return resolved.isEmpty ? null : resolved;
    }

    var normalizedEmail = (accountEmail ?? '').trim().toLowerCase();
    if (normalizedEmail.isEmpty || normalizedEmail == 'loading') {
      normalizedEmail =
          (await TokenService.getUserEmail() ?? '').trim().toLowerCase();
    }

    if (normalizedEmail.isNotEmpty) {
      final cliksToken = normalizeBearerToken(
        await TokenService.getCliksAccessToken(normalizedEmail),
      );
      if (TokenService.isValidJwt(cliksToken) && !isJwtExpired(cliksToken)) {
        return cliksToken;
      }

      final bnxToken = normalizeBearerToken(
        await TokenService.getTokenForAccount(normalizedEmail),
      );
      if (TokenService.isValidJwt(bnxToken)) {
        final existing = _inFlightSso[normalizedEmail];
        final future =
            existing ?? _exchangeBnxForCliksToken(normalizedEmail, bnxToken);
        _inFlightSso[normalizedEmail] = future;
        try {
          final ssoToken = await future;
          if (ssoToken != null && ssoToken.isNotEmpty) {
            return ssoToken;
          }
        } finally {
          if (identical(_inFlightSso[normalizedEmail], future)) {
            _inFlightSso.remove(normalizedEmail);
          }
        }
      }
    }

    final activeCliks = normalizeBearerToken(
      await TokenService.getCliksAccessToken(),
    );
    if (TokenService.isValidJwt(activeCliks) && !isJwtExpired(activeCliks)) {
      return activeCliks;
    }

    final activeBnx = normalizeBearerToken(await TokenService.getAccessToken());
    if (TokenService.isValidJwt(activeBnx)) {
      final lockKey = normalizedEmail.isEmpty ? '__default__' : normalizedEmail;
      final existing = _inFlightSso[lockKey];
      final future = existing ?? _exchangeBnxForCliksToken(normalizedEmail, activeBnx);
      _inFlightSso[lockKey] = future;
      try {
        final ssoToken = await future;
        if (ssoToken != null && ssoToken.isNotEmpty) {
          return ssoToken;
        }
      } finally {
        if (identical(_inFlightSso[lockKey], future)) {
          _inFlightSso.remove(lockKey);
        }
      }
    }
    return null;
  }

  /// Single-flight 401 recovery: clears stale Cliks token, re-runs SSO (or
  /// refreshes BNX token then re-runs SSO), and returns fresh JWT or `null`.
  Future<String?> _refreshAndReAuth(String? accountEmail) async {
    var normalizedEmail = (accountEmail ?? '').trim().toLowerCase();
    if (normalizedEmail.isEmpty || normalizedEmail == 'loading') {
      normalizedEmail =
          (await TokenService.getUserEmail() ?? '').trim().toLowerCase();
    }
    final lockKey = normalizedEmail.isEmpty ? '__default__' : normalizedEmail;

    final inFlight = _inFlightRefresh[lockKey];
    if (inFlight != null) {
      return inFlight;
    }

    final future = () async {
      if (_customTokenRefresher != null) {
        final custom = normalizeBearerToken(
          await _customTokenRefresher(accountEmail),
        );
        return custom.isEmpty ? null : custom;
      }

      await invalidateAuthCache(normalizedEmail);

      // 1. Try SSO exchange with current BNX token
      final bnxToken = normalizeBearerToken(
        normalizedEmail.isNotEmpty
            ? await TokenService.getTokenForAccount(normalizedEmail)
            : await TokenService.getAccessToken(),
      );
      if (TokenService.isValidJwt(bnxToken) && !isJwtExpired(bnxToken)) {
        final sso = await _exchangeBnxForCliksToken(normalizedEmail, bnxToken);
        if (sso != null && sso.isNotEmpty) {
          return sso;
        }
      }

      // 2. BNX token expired or rejected -> try BNX refresh token + SSO
      final refreshedSso = await _refreshBnxTokenAndExchange(normalizedEmail);
      if (refreshedSso != null && refreshedSso.isNotEmpty) {
        return refreshedSso;
      }

      await invalidateAuthCache(normalizedEmail);
      return null;
    }();

    _inFlightRefresh[lockKey] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightRefresh[lockKey], future)) {
        _inFlightRefresh.remove(lockKey);
      }
    }
  }

  Uri _buildUri(String endpoint, [Map<String, String>? queryParameters]) {
    final normalizedPath = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    final uri = Uri.parse('$baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    final filtered = <String, String>{};
    queryParameters.forEach((key, value) {
      if (value.trim().isNotEmpty) {
        filtered[key] = value.trim();
      }
    });
    return filtered.isEmpty ? uri : uri.replace(queryParameters: filtered);
  }

  Future<Map<String, String>> _buildHeaders({
    String? accountEmail,
    String? branchId,
    String? tokenOverride,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final token = normalizeBearerToken(
      tokenOverride ?? await _resolveToken(accountEmail),
    );
    if (token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final cleanBranch = (branchId ?? '').trim();
    if (cleanBranch.isNotEmpty && cleanBranch != 'All Showrooms') {
      headers['x-branch-id'] = cleanBranch;
    }
    return headers;
  }

  dynamic _parseEnvelope(http.Response response) {
    final raw = response.body.trim();
    if (raw.isEmpty) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return <String, dynamic>{};
      }
      throw HrStaffApiException(
        statusCode: response.statusCode,
        message: _friendlyHttpError(response.statusCode),
      );
    }

    dynamic decoded;
    try {
      decoded = json.decode(raw);
    } catch (_) {
      throw HrStaffApiException(
        statusCode: response.statusCode,
        message: 'Invalid server response format.',
        errorCode: 'INVALID_JSON',
      );
    }

    if (decoded is Map<String, dynamic>) {
      final isSuccessFlag = decoded['success'];
      if (response.statusCode >= 400 || isSuccessFlag == false) {
        final rawError = decoded['error'];
        String? parsedCode;
        String? parsedErrorMessage;
        if (rawError is Map) {
          parsedCode = rawError['code']?.toString();
          parsedErrorMessage = rawError['message']?.toString();
        } else if (rawError != null) {
          parsedCode = rawError.toString();
        }
        final topMessage = decoded['message']?.toString();
        final resolvedMessage =
            (topMessage != null && topMessage.trim().isNotEmpty)
                ? topMessage.trim()
                : (parsedErrorMessage != null &&
                        parsedErrorMessage.trim().isNotEmpty)
                    ? '${parsedErrorMessage.trim()} (HTTP ${response.statusCode})'
                    : _friendlyHttpError(response.statusCode);
        throw HrStaffApiException(
          statusCode: response.statusCode >= 400 ? response.statusCode : 400,
          message: resolvedMessage,
          errorCode: parsedCode,
        );
      }
      if (decoded.containsKey('data')) {
        return decoded['data'];
      }
      return decoded;
    }

    if (response.statusCode >= 400) {
      throw HrStaffApiException(
        statusCode: response.statusCode,
        message: _friendlyHttpError(response.statusCode),
      );
    }
    return decoded;
  }

  String _friendlyHttpError(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Invalid HR request parameters.';
      case 401:
        return 'Session expired. Please sign in again.';
      case 403:
        return 'Access denied for this business or branch.';
      case 404:
        return 'HR endpoint or record not found.';
      case 422:
        return 'Validation failed. Please check employee details.';
      default:
        if (statusCode >= 500) {
          return 'Server error ($statusCode). Please try again.';
        }
        return 'Request failed ($statusCode).';
    }
  }

  Future<dynamic> _execute(
    String method,
    Uri uri, {
    required String? accountEmail,
    required String? branchId,
    required Future<http.Response> Function(Map<String, String> headers)
        requestFn,
  }) async {
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final sw = Stopwatch()..start();
    final hasAuth = headers.containsKey('Authorization');
    final branch = headers['x-branch-id'];
    debugPrint(
      '[HR API REQUEST] $method $uri (auth: $hasAuth${branch != null ? ', branch: $branch' : ''})',
    );

    try {
      var response = await requestFn(headers).timeout(timeout);
      sw.stop();
      debugPrint(
        '[HR API RESPONSE] $method $uri | Status: ${response.statusCode} | ${sw.elapsedMilliseconds}ms',
      );

      if (response.statusCode == 401) {
        debugPrint(
          '[HR API AUTH] 401 Unauthorized on $method $uri — attempting single-flight refresh/SSO',
        );
        final refreshedToken = await _refreshAndReAuth(accountEmail);
        if (refreshedToken != null && refreshedToken.isNotEmpty) {
          final retryHeaders = await _buildHeaders(
            accountEmail: accountEmail,
            branchId: branchId,
            tokenOverride: refreshedToken,
          );
          final retrySw = Stopwatch()..start();
          debugPrint(
            '[HR API RETRY] $method $uri (auth: true${retryHeaders.containsKey('x-branch-id') ? ', branch: ${retryHeaders['x-branch-id']}' : ''})',
          );
          response = await requestFn(retryHeaders).timeout(timeout);
          retrySw.stop();
          debugPrint(
            '[HR API RESPONSE] $method $uri | Status: ${response.statusCode} | ${retrySw.elapsedMilliseconds}ms',
          );
        }
        if (response.statusCode == 401) {
          await invalidateAuthCache(accountEmail);
        }
      }

      final parsed = _parseEnvelope(response);
      if (parsed is List) {
        debugPrint('[HR API DATA] $method $uri | List(${parsed.length})');
      } else if (parsed is Map) {
        debugPrint(
          '[HR API DATA] $method $uri | Map(keys: ${parsed.keys.take(10).join(', ')})',
        );
      }
      return parsed;
    } on HrStaffApiException catch (e) {
      sw.stop();
      debugPrint(
        '[HR API ERROR] $method $uri | Status: ${e.statusCode} | ${e.message}',
      );
      rethrow;
    } on SocketException {
      sw.stop();
      debugPrint('[HR API ERROR] $method $uri | Network unavailable');
      throw const HrStaffApiException(
        statusCode: 0,
        message: 'Network unavailable. Check your internet connection.',
        errorCode: 'NETWORK_ERROR',
      );
    } on TimeoutException {
      sw.stop();
      debugPrint(
        '[HR API ERROR] $method $uri | Timeout (${sw.elapsedMilliseconds}ms)',
      );
      throw const HrStaffApiException(
        statusCode: 408,
        message: 'Request timed out. Please try again.',
        errorCode: 'TIMEOUT',
      );
    } on http.ClientException catch (e) {
      sw.stop();
      debugPrint(
        '[HR API ERROR] $method $uri | ClientException: ${e.message}',
      );
      throw HrStaffApiException(
        statusCode: 0,
        message: 'Network error: ${e.message}',
        errorCode: 'CLIENT_ERROR',
      );
    }
  }

  Future<dynamic> get(
    String endpoint, {
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
  }) async {
    final uri = _buildUri(endpoint, queryParameters);
    return _execute(
      'GET',
      uri,
      accountEmail: accountEmail,
      branchId: branchId,
      requestFn: (headers) => _client.get(uri, headers: headers),
    );
  }

  Future<dynamic> post(
    String endpoint, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(endpoint);
    return _execute(
      'POST',
      uri,
      accountEmail: accountEmail,
      branchId: branchId,
      requestFn: (headers) => _client.post(
        uri,
        headers: headers,
        body: body != null ? json.encode(body) : null,
      ),
    );
  }

  Future<dynamic> put(
    String endpoint, {
    required Map<String, dynamic> body,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(endpoint);
    return _execute(
      'PUT',
      uri,
      accountEmail: accountEmail,
      branchId: branchId,
      requestFn: (headers) => _client.put(
        uri,
        headers: headers,
        body: json.encode(body),
      ),
    );
  }

  Future<dynamic> patch(
    String endpoint, {
    required Map<String, dynamic> body,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(endpoint);
    return _execute(
      'PATCH',
      uri,
      accountEmail: accountEmail,
      branchId: branchId,
      requestFn: (headers) => _client.patch(
        uri,
        headers: headers,
        body: json.encode(body),
      ),
    );
  }

  Future<dynamic> delete(
    String endpoint, {
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(endpoint);
    return _execute(
      'DELETE',
      uri,
      accountEmail: accountEmail,
      branchId: branchId,
      requestFn: (headers) => _client.delete(uri, headers: headers),
    );
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/token_service.dart';

class SupplierApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const SupplierApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;

  @override
  String toString() => 'SupplierApiException($statusCode, $errorCode): $message';
}

typedef SupplierTokenResolver = Future<String?> Function(String? accountEmail);

/// Centralized HTTP client for Books -> Purchases -> Suppliers APIs.
class SupplierApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final String baseUrl;
  final http.Client _client;
  final SupplierTokenResolver _tokenResolver;
  final Duration timeout;

  SupplierApiService({
    String? baseUrl,
    http.Client? client,
    SupplierTokenResolver? tokenResolver,
    this.timeout = const Duration(seconds: 20),
  })  : baseUrl = (baseUrl ?? defaultBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _tokenResolver = tokenResolver ?? _defaultTokenResolver;

  static final Map<String, Future<String?>> _inFlightSso = {};

  static Future<String?> _exchangeBnxForCliksToken(
    String emailKey,
    String bnxToken,
  ) async {
    final endpoints = <String>[
      '$defaultBaseUrl/auth/sso',
      'https://cliks.beta-softnet.com/api/v1/auth/sso',
    ];
    for (final url in endpoints) {
      try {
        final res = await http
            .post(
              Uri.parse(url),
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: json.encode({'bnxToken': bnxToken}),
            )
            .timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) {
          final decoded = json.decode(res.body);
          if (decoded is Map) {
            final data = decoded['data'];
            final token =
                (data is Map ? data['accessToken'] : decoded['accessToken'])?.toString();
            if (token != null && TokenService.isValidJwt(token)) {
              if (emailKey.isNotEmpty) {
                await TokenService.saveCliksAccessToken(token, emailKey);
              }
              return token;
            }
          }
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<String?> _defaultTokenResolver(String? accountEmail) async {
    var normalizedEmail = (accountEmail ?? '').trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      normalizedEmail = (await TokenService.getUserEmail() ?? '').trim().toLowerCase();
    }

    if (normalizedEmail.isNotEmpty) {
      final cliksToken = await TokenService.getCliksAccessToken(normalizedEmail);
      if (cliksToken != null && TokenService.isValidJwt(cliksToken)) {
        return cliksToken;
      }
      final bnxToken = await TokenService.getTokenForAccount(normalizedEmail);
      if (bnxToken != null && TokenService.isValidJwt(bnxToken)) {
        final existing = _inFlightSso[normalizedEmail];
        final future = existing ?? _exchangeBnxForCliksToken(normalizedEmail, bnxToken);
        _inFlightSso[normalizedEmail] = future;
        try {
          final ssoToken = await future;
          if (ssoToken != null && ssoToken.isNotEmpty) {
            return ssoToken;
          }
        } finally {
          _inFlightSso.remove(normalizedEmail);
        }
      }
    }

    final globalCliks = await TokenService.getCliksAccessToken();
    if (globalCliks != null && TokenService.isValidJwt(globalCliks)) {
      return globalCliks;
    }

    final legacyToken = await TokenService.getAccessToken();
    if (legacyToken != null && TokenService.isValidJwt(legacyToken)) {
      return legacyToken;
    }
    return null;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final rawUri = Uri.parse('$baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return rawUri;
    }
    final filtered = <String, String>{};
    queryParameters.forEach((key, value) {
      if (value.trim().isNotEmpty) {
        filtered[key] = value.trim();
      }
    });
    return rawUri.replace(
      queryParameters: filtered.isEmpty ? null : {...rawUri.queryParameters, ...filtered},
    );
  }

  Future<Map<String, String>> _buildHeaders({
    String? accountEmail,
    String? branchId,
  }) async {
    final token = await _tokenResolver(accountEmail);
    if (token == null || token.trim().isEmpty) {
      throw const SupplierApiException(
        statusCode: 401,
        message: 'Authentication token is not ready for the active session.',
        errorCode: 'MISSING_AUTH_TOKEN',
      );
    }
    final headers = <String, String>{
      'Authorization': 'Bearer ${token.trim()}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final trimmedBranch = branchId?.trim() ?? '';
    if (trimmedBranch.isNotEmpty) {
      headers['x-branch-id'] = trimmedBranch;
    }
    return headers;
  }

  Future<dynamic> get(
    String path, {
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
    bool allowRawText = false,
  }) =>
      _request(
        'GET',
        path,
        accountEmail: accountEmail,
        branchId: branchId,
        queryParameters: queryParameters,
        allowRawText: allowRawText,
      );

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) =>
      _request(
        'POST',
        path,
        body: body,
        accountEmail: accountEmail,
        branchId: branchId,
      );

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) =>
      _request(
        'PUT',
        path,
        body: body,
        accountEmail: accountEmail,
        branchId: branchId,
      );

  Future<dynamic> delete(
    String path, {
    String? accountEmail,
    String? branchId,
  }) =>
      _request(
        'DELETE',
        path,
        accountEmail: accountEmail,
        branchId: branchId,
      );

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
    bool allowRawText = false,
  }) async {
    final uri = _buildUri(path, queryParameters);
    final headers = await _buildHeaders(accountEmail: accountEmail, branchId: branchId);
    final encodedBody = body != null ? json.encode(body) : null;
    final sw = Stopwatch()..start();

    if (kDebugMode) {
      final branchTag =
          headers.containsKey('x-branch-id') ? ', branch: ${headers['x-branch-id']}' : '';
      debugPrint('[SUPPLIER API REQUEST] $method $uri (auth: true$branchTag)');
    }

    try {
      late http.Response response;
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(timeout);
          break;
        case 'POST':
          response =
              await _client.post(uri, headers: headers, body: encodedBody).timeout(timeout);
          break;
        case 'PUT':
          response =
              await _client.put(uri, headers: headers, body: encodedBody).timeout(timeout);
          break;
        case 'DELETE':
          response = await _client.delete(uri, headers: headers).timeout(timeout);
          break;
        default:
          throw UnsupportedError('Unsupported HTTP method: $method');
      }
      sw.stop();

      if (kDebugMode) {
        debugPrint(
          '[SUPPLIER API RESPONSE] $method $uri | Status: ${response.statusCode} | ${sw.elapsedMilliseconds}ms',
        );
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.trim().isEmpty) return null;
        if (allowRawText && !_looksLikeJson(response.body)) {
          return response.body;
        }
        return _unwrap(response.body, response.statusCode, allowRawText: allowRawText);
      }

      final parsedErr = _tryDecodeError(response.body);
      final errMsg = parsedErr.message ?? 'Request failed (HTTP ${response.statusCode})';
      if (kDebugMode) {
        debugPrint(
          '[SUPPLIER API ERROR] $method $uri | Status: ${response.statusCode} | $errMsg',
        );
      }
      throw SupplierApiException(
        statusCode: response.statusCode,
        message: errMsg,
        errorCode: parsedErr.errorCode,
      );
    } on SupplierApiException {
      rethrow;
    } on TimeoutException {
      sw.stop();
      throw const SupplierApiException(
        statusCode: 408,
        message: 'Supplier API request timed out.',
        errorCode: 'TIMEOUT',
      );
    } on SocketException catch (e) {
      sw.stop();
      throw SupplierApiException(
        statusCode: 0,
        message: 'Network error: ${e.message}',
        errorCode: 'NETWORK_ERROR',
      );
    } catch (e) {
      sw.stop();
      throw SupplierApiException(
        statusCode: 0,
        message: e.toString(),
        errorCode: 'UNKNOWN_ERROR',
      );
    }
  }

  bool _looksLikeJson(String body) {
    final t = body.trimLeft();
    return t.startsWith('{') || t.startsWith('[');
  }

  dynamic _unwrap(String rawBody, int statusCode, {bool allowRawText = false}) {
    try {
      final decoded = json.decode(rawBody);
      if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        if (map['success'] == false) {
          throw SupplierApiException(
            statusCode: statusCode,
            message: (map['message'] ?? 'Request rejected by server.').toString(),
            errorCode: map['error']?.toString(),
          );
        }
        if (map.containsKey('data')) return map['data'];
        return map;
      }
      return decoded;
    } on SupplierApiException {
      rethrow;
    } catch (_) {
      if (allowRawText) return rawBody;
      throw SupplierApiException(
        statusCode: statusCode,
        message: 'Invalid JSON response from server.',
        errorCode: 'INVALID_JSON',
      );
    }
  }

  ({String? message, String? errorCode}) _tryDecodeError(String rawBody) {
    try {
      final decoded = json.decode(rawBody);
      if (decoded is Map) {
        return (
          message: decoded['message']?.toString() ?? decoded['error']?.toString(),
          errorCode: decoded['error']?.toString() ?? decoded['code']?.toString(),
        );
      }
    } catch (_) {}
    final trimmed = rawBody.trim();
    return (message: trimmed.isEmpty ? null : trimmed, errorCode: null);
  }
}

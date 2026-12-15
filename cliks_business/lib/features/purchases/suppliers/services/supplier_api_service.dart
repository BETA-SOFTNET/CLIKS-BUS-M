import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/cliks_auth_service.dart';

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
  final bool _usesDefaultAuth;
  final Duration timeout;

  SupplierApiService({
    String? baseUrl,
    http.Client? client,
    SupplierTokenResolver? tokenResolver,
    this.timeout = const Duration(seconds: 20),
  })  : baseUrl = (baseUrl ?? defaultBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _usesDefaultAuth = tokenResolver == null,
        _tokenResolver = tokenResolver ?? _defaultTokenResolver;

  static Future<String?> _defaultTokenResolver(String? accountEmail) {
    return CliksAuthService.instance.ensureValidCliksToken(
      accountEmail: accountEmail,
    );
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
    var headers = await _buildHeaders(accountEmail: accountEmail, branchId: branchId);
    final encodedBody = body != null ? json.encode(body) : null;
    final sw = Stopwatch()..start();

    if (kDebugMode) {
      final branchTag =
          headers.containsKey('x-branch-id') ? ', branch: ${headers['x-branch-id']}' : '';
      debugPrint('[SUPPLIER API REQUEST] $method $uri (auth: true$branchTag)');
    }

    Future<http.Response> dispatch(Map<String, String> h) {
      switch (method) {
        case 'GET':
          return _client.get(uri, headers: h).timeout(timeout);
        case 'POST':
          return _client.post(uri, headers: h, body: encodedBody).timeout(timeout);
        case 'PUT':
          return _client.put(uri, headers: h, body: encodedBody).timeout(timeout);
        case 'DELETE':
          return _client.delete(uri, headers: h).timeout(timeout);
        default:
          throw UnsupportedError('Unsupported HTTP method: $method');
      }
    }

    try {
      var response = await dispatch(headers);
      if (response.statusCode == 401 && _usesDefaultAuth) {
        final refreshed = await CliksAuthService.instance.refreshCliksSession(
          accountEmail: accountEmail,
        );
        if (refreshed != null && refreshed.isNotEmpty) {
          headers = {
            ...headers,
            'Authorization': 'Bearer $refreshed',
          };
          response = await dispatch(headers);
        }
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

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/cliks_auth_service.dart';

class StockApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const StockApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => 'StockApiException($statusCode, $errorCode): $message';
}

typedef StockTokenResolver = Future<String?> Function(String? accountEmail);

/// Centralized HTTP client for Books -> Inventory -> Stock Items APIs.
class StockApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final String baseUrl;
  final http.Client _client;
  final StockTokenResolver _tokenResolver;
  final bool _usesDefaultAuth;
  final Duration timeout;

  StockApiService({
    String? baseUrl,
    http.Client? client,
    StockTokenResolver? tokenResolver,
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

  static String? sanitizeBranchId(String? branchId) {
    final trimmed = branchId?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower == 'all' ||
        lower == 'all showrooms' ||
        lower.startsWith('all ')) {
      return null;
    }
    return trimmed;
  }

  Uri _buildUri(String path, Map<String, String>? queryParams) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath');
    if (queryParams == null || queryParams.isEmpty) return uri;
    final filtered = <String, String>{};
    queryParams.forEach((k, v) {
      if (v.trim().isNotEmpty) filtered[k] = v.trim();
    });
    if (filtered.isEmpty) return uri;
    return uri.replace(queryParameters: filtered);
  }

  Future<Map<String, String>> _buildHeaders({
    String? accountEmail,
    String? branchId,
  }) async {
    final token = await _tokenResolver(accountEmail);
    if (token == null || token.trim().isEmpty) {
      throw const StockApiException(
        statusCode: 401,
        errorCode: 'MISSING_TOKEN',
        message: 'Authentication token unavailable for this account.',
      );
    }

    final headers = <String, String>{
      'Authorization': 'Bearer ${token.trim()}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-API-Version': 'v1',
    };

    final cleanBranch = sanitizeBranchId(branchId);
    if (cleanBranch != null) {
      headers['x-branch-id'] = cleanBranch;
    }
    return headers;
  }

  dynamic _parseResponse(http.Response response, String method, Uri uri) {
    dynamic decoded;
    if (response.body.trim().isNotEmpty) {
      try {
        decoded = json.decode(response.body);
      } catch (_) {
        decoded = response.body;
      }
    }

    final isSuccessCode = response.statusCode >= 200 && response.statusCode < 300;
    if (decoded is Map) {
      final successFlag = decoded['success'];
      if (successFlag == false || !isSuccessCode) {
        final msg = (decoded['message'] ??
                decoded['error'] ??
                'Request failed (${response.statusCode})')
            .toString();
        throw StockApiException(
          statusCode: response.statusCode,
          errorCode: decoded['error']?.toString(),
          message: msg,
        );
      }
      return decoded;
    }

    if (!isSuccessCode) {
      throw StockApiException(
        statusCode: response.statusCode,
        errorCode: 'HTTP_${response.statusCode}',
        message: 'Request $method ${uri.path} failed (${response.statusCode}).',
      );
    }
    return decoded;
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? queryParams,
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(path, queryParams);
    var headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final sw = Stopwatch()..start();

    Future<http.Response> dispatch(Map<String, String> h) {
      switch (method) {
        case 'GET':
          return _client.get(uri, headers: h).timeout(timeout);
        case 'POST':
          return _client
              .post(
                uri,
                headers: h,
                body: body != null ? json.encode(body) : json.encode({}),
              )
              .timeout(timeout);
        case 'PATCH':
          return _client
              .patch(
                uri,
                headers: h,
                body: body != null ? json.encode(body) : json.encode({}),
              )
              .timeout(timeout);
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

      if (kDebugMode) {
        debugPrint(
          '[STOCKS API] $method $uri | Status: ${response.statusCode} | ${sw.elapsedMilliseconds}ms',
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          debugPrint(
            '[STOCKS API ERROR] $method $uri | Status: ${response.statusCode} | Body: ${response.body}',
          );
        }
      }
      return _parseResponse(response, method, uri);
    } on StockApiException {
      rethrow;
    } on TimeoutException {
      throw StockApiException(
        statusCode: 408,
        errorCode: 'TIMEOUT',
        message: 'Request timed out ($method ${uri.path}).',
      );
    } on SocketException {
      throw StockApiException(
        statusCode: 503,
        errorCode: 'NETWORK_ERROR',
        message: 'Network error while reaching ${uri.path}.',
      );
    } catch (e) {
      throw StockApiException(
        statusCode: 500,
        errorCode: 'UNEXPECTED_ERROR',
        message: e.toString(),
      );
    }
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParams,
    String? accountEmail,
    String? branchId,
  }) =>
      _send(
        'GET',
        path,
        queryParams: queryParams,
        accountEmail: accountEmail,
        branchId: branchId,
      );

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) =>
      _send(
        'POST',
        path,
        body: body,
        accountEmail: accountEmail,
        branchId: branchId,
      );

  Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) =>
      _send(
        'PATCH',
        path,
        body: body,
        accountEmail: accountEmail,
        branchId: branchId,
      );
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/cliks_auth_service.dart';

class ExpensesApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const ExpensesApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;

  @override
  String toString() => 'ExpensesApiException($statusCode, $errorCode): $message';
}

typedef ExpensesTokenResolver = Future<String?> Function(String? accountEmail);

/// Centralized HTTP client for Books -> Finance -> Expenses APIs.
/// Uses `https://api.cliksbusiness.com/api/v1` (or `CLIKS_BOOKS_API_URL` override),
/// attaches `Authorization`, `Content-Type`, `Accept`, and optional `x-branch-id`,
/// and enforces standard envelope parsing without ever logging tokens.
class ExpensesApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final String baseUrl;
  final http.Client _client;
  final ExpensesTokenResolver _tokenResolver;
  final bool _usesDefaultAuth;
  final Duration timeout;

  ExpensesApiService({
    String? baseUrl,
    http.Client? client,
    ExpensesTokenResolver? tokenResolver,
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
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final token = await _tokenResolver(accountEmail);
    if (token != null && token.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${token.trim()}';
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
      throw ExpensesApiException(
        statusCode: response.statusCode,
        message: _friendlyHttpError(response.statusCode),
      );
    }

    dynamic decoded;
    try {
      decoded = json.decode(raw);
    } catch (_) {
      throw ExpensesApiException(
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
        final resolvedMessage = (topMessage != null && topMessage.trim().isNotEmpty)
            ? topMessage.trim()
            : (parsedErrorMessage != null && parsedErrorMessage.trim().isNotEmpty)
                ? '${parsedErrorMessage.trim()} (HTTP ${response.statusCode})'
                : _friendlyHttpError(response.statusCode);
        throw ExpensesApiException(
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
      throw ExpensesApiException(
        statusCode: response.statusCode,
        message: _friendlyHttpError(response.statusCode),
      );
    }
    return decoded;
  }

  String _friendlyHttpError(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Invalid expense request parameters.';
      case 401:
        return 'Session expired. Please sign in again.';
      case 403:
        return 'Access denied for this business or branch.';
      case 404:
        return 'Expense resource not found.';
      case 422:
        return 'Validation failed. Please check your input.';
      default:
        if (statusCode >= 500) {
          return 'Server error ($statusCode). Please try again.';
        }
        return 'Request failed ($statusCode).';
    }
  }

  Future<dynamic> _execute(
    String method,
    Uri uri,
    String? accountEmail,
    String? branchId,
    Future<http.Response> Function(Map<String, String> headers) requestFn,
  ) async {
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final sw = Stopwatch()..start();
    final hasAuth = headers.containsKey('Authorization');
    final branch = headers['x-branch-id'];
    debugPrint(
      '[EXPENSES API REQUEST] $method $uri (auth: $hasAuth${branch != null ? ', branch: $branch' : ''})',
    );
    try {
      var response = await requestFn(headers).timeout(timeout);
      if (response.statusCode == 401 && _usesDefaultAuth) {
        final refreshed = await CliksAuthService.instance.refreshCliksSession(
          accountEmail: accountEmail,
        );
        if (refreshed != null && refreshed.isNotEmpty) {
          final retryHeaders = {
            ...headers,
            'Authorization': 'Bearer $refreshed',
          };
          debugPrint('[EXPENSES API RETRY] $method $uri (retry_count=1)');
          response = await requestFn(retryHeaders).timeout(timeout);
        }
      }
      sw.stop();
      debugPrint(
        '[EXPENSES API RESPONSE] $method $uri | Status: ${response.statusCode} | ${sw.elapsedMilliseconds}ms',
      );
      return _parseEnvelope(response);
    } on ExpensesApiException catch (e) {
      sw.stop();
      debugPrint(
        '[EXPENSES API ERROR] $method $uri | Status: ${e.statusCode} | ${e.message}',
      );
      rethrow;
    } on SocketException {
      sw.stop();
      debugPrint('[EXPENSES API ERROR] $method $uri | Network unavailable');
      throw const ExpensesApiException(
        statusCode: 0,
        message: 'Network unavailable. Check your internet connection.',
        errorCode: 'NETWORK_ERROR',
      );
    } on TimeoutException {
      sw.stop();
      debugPrint('[EXPENSES API ERROR] $method $uri | Timeout (${sw.elapsedMilliseconds}ms)');
      throw const ExpensesApiException(
        statusCode: 408,
        message: 'Request timed out. Please try again.',
        errorCode: 'TIMEOUT',
      );
    } on http.ClientException catch (e) {
      sw.stop();
      debugPrint('[EXPENSES API ERROR] $method $uri | ClientException: ${e.message}');
      throw ExpensesApiException(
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
      accountEmail,
      branchId,
      (h) => _client.get(uri, headers: h),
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
      accountEmail,
      branchId,
      (h) => _client.post(
        uri,
        headers: h,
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
      accountEmail,
      branchId,
      (h) => _client.put(uri, headers: h, body: json.encode(body)),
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
      accountEmail,
      branchId,
      (h) => _client.delete(uri, headers: h),
    );
  }
}

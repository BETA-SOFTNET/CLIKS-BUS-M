import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/token_service.dart';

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
  final Duration timeout;

  ExpensesApiService({
    String? baseUrl,
    http.Client? client,
    ExpensesTokenResolver? tokenResolver,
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
            final token = (data is Map ? data['accessToken'] : decoded['accessToken'])?.toString();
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
          if (identical(_inFlightSso[normalizedEmail], future)) {
            _inFlightSso.remove(normalizedEmail);
          }
        }
      }
      final fallbackAccountToken = await TokenService.getTokenForAccount(normalizedEmail);
      if (fallbackAccountToken != null && fallbackAccountToken.isNotEmpty) {
        return fallbackAccountToken;
      }
    }

    final activeCliks = await TokenService.getCliksAccessToken();
    if (activeCliks != null && TokenService.isValidJwt(activeCliks)) {
      return activeCliks;
    }
    return TokenService.getAccessToken();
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
    Map<String, String> headers,
    Future<http.Response> Function() requestFn,
  ) async {
    final sw = Stopwatch()..start();
    final hasAuth = headers.containsKey('Authorization');
    final branch = headers['x-branch-id'];
    debugPrint(
      '[EXPENSES API REQUEST] $method $uri (auth: $hasAuth${branch != null ? ', branch: $branch' : ''})',
    );
    try {
      final response = await requestFn().timeout(timeout);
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
    final headers = await _buildHeaders(accountEmail: accountEmail, branchId: branchId);
    return _execute('GET', uri, headers, () => _client.get(uri, headers: headers));
  }

  Future<dynamic> post(
    String endpoint, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(endpoint);
    final headers = await _buildHeaders(accountEmail: accountEmail, branchId: branchId);
    return _execute(
      'POST',
      uri,
      headers,
      () => _client.post(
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
    final headers = await _buildHeaders(accountEmail: accountEmail, branchId: branchId);
    return _execute('PUT', uri, headers, () => _client.put(uri, headers: headers, body: json.encode(body)));
  }

  Future<dynamic> delete(
    String endpoint, {
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(endpoint);
    final headers = await _buildHeaders(accountEmail: accountEmail, branchId: branchId);
    return _execute('DELETE', uri, headers, () => _client.delete(uri, headers: headers));
  }
}

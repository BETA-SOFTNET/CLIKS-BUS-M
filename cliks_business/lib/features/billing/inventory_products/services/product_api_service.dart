import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/token_service.dart';

class ProductApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const ProductApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => 'ProductApiException($statusCode, $errorCode): $message';
}

typedef ProductTokenResolver = Future<String?> Function(String? accountEmail);

/// Centralized HTTP client for Books -> Inventory -> Products APIs.
class ProductApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final String baseUrl;
  final http.Client _client;
  final ProductTokenResolver _tokenResolver;
  final Duration timeout;

  ProductApiService({
    String? baseUrl,
    http.Client? client,
    ProductTokenResolver? tokenResolver,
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
            final token = (data is Map
                    ? data['accessToken']
                    : decoded['accessToken'])
                ?.toString();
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
      normalizedEmail =
          (await TokenService.getUserEmail() ?? '').trim().toLowerCase();
    }

    if (normalizedEmail.isNotEmpty) {
      final cliksToken =
          await TokenService.getCliksAccessToken(normalizedEmail);
      if (cliksToken != null && TokenService.isValidJwt(cliksToken)) {
        return cliksToken;
      }

      final bnxToken = await TokenService.getTokenForAccount(normalizedEmail);
      if (bnxToken != null && bnxToken.trim().isNotEmpty) {
        final existing = _inFlightSso[normalizedEmail];
        if (existing != null) return existing;
        final future =
            _exchangeBnxForCliksToken(normalizedEmail, bnxToken.trim());
        _inFlightSso[normalizedEmail] = future;
        try {
          final exchanged = await future;
          if (exchanged != null && TokenService.isValidJwt(exchanged)) {
            return exchanged;
          }
        } finally {
          _inFlightSso.remove(normalizedEmail);
        }
      }
    }

    final fallback = await TokenService.getAccessToken();
    if (fallback != null && TokenService.isValidJwt(fallback)) {
      return fallback;
    }

    return null;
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
      throw const ProductApiException(
        statusCode: 401,
        errorCode: 'MISSING_TOKEN',
        message: 'Authentication token unavailable for this account.',
      );
    }

    final headers = <String, String>{
      'Authorization': 'Bearer ${token.trim()}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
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
        throw ProductApiException(
          statusCode: response.statusCode,
          errorCode: decoded['error']?.toString(),
          message: msg,
        );
      }
      return decoded;
    }

    if (!isSuccessCode) {
      throw ProductApiException(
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
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final sw = Stopwatch()..start();

    try {
      late http.Response response;
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(timeout);
          break;
        case 'POST':
          response = await _client
              .post(
                uri,
                headers: headers,
                body: body != null ? json.encode(body) : json.encode({}),
              )
              .timeout(timeout);
          break;
        case 'PUT':
          response = await _client
              .put(
                uri,
                headers: headers,
                body: body != null ? json.encode(body) : json.encode({}),
              )
              .timeout(timeout);
          break;
        case 'DELETE':
          response = await _client
              .delete(uri, headers: headers)
              .timeout(timeout);
          break;
        default:
          throw UnsupportedError('Unsupported HTTP method: $method');
      }

      if (kDebugMode) {
        debugPrint(
          '[PRODUCTS API] $method $uri | Status: ${response.statusCode} | ${sw.elapsedMilliseconds}ms',
        );
      }
      return _parseResponse(response, method, uri);
    } on ProductApiException {
      rethrow;
    } on TimeoutException {
      throw ProductApiException(
        statusCode: 408,
        errorCode: 'TIMEOUT',
        message: 'Request timed out ($method ${uri.path}).',
      );
    } on SocketException {
      throw ProductApiException(
        statusCode: 503,
        errorCode: 'NETWORK_ERROR',
        message: 'Network error while reaching ${uri.path}.',
      );
    } catch (e) {
      throw ProductApiException(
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

  /// Fetches raw text response (e.g., CSV export from `GET /products/export?format=csv`).
  Future<String> getRawText(
    String path, {
    Map<String, String>? queryParams,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(path, queryParams);
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    headers['Accept'] = 'text/csv, application/json, */*';
    final response = await _client.get(uri, headers: headers).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ProductApiException(
        statusCode: response.statusCode,
        errorCode: 'HTTP_${response.statusCode}',
        message: 'Export failed (${response.statusCode}).',
      );
    }
    return response.body;
  }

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

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) =>
      _send(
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
      _send(
        'DELETE',
        path,
        accountEmail: accountEmail,
        branchId: branchId,
      );
}

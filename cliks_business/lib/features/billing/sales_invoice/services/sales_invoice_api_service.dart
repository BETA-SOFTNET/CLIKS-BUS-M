import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/token_service.dart';

class SalesInvoiceApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const SalesInvoiceApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => 'SalesInvoiceApiException($statusCode, $errorCode): $message';
}

typedef SalesInvoiceTokenResolver = Future<String?> Function(String? accountEmail);

/// Centralized HTTP client for Books -> Sales -> Sales Invoice APIs.
class SalesInvoiceApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final String baseUrl;
  final http.Client _client;
  final SalesInvoiceTokenResolver _tokenResolver;
  final Duration timeout;

  SalesInvoiceApiService({
    String? baseUrl,
    http.Client? client,
    SalesInvoiceTokenResolver? tokenResolver,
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
      if (bnxToken != null && bnxToken.trim().isNotEmpty) {
        final existing = _inFlightSso[normalizedEmail];
        if (existing != null) return existing;
        final future = _exchangeBnxForCliksToken(normalizedEmail, bnxToken.trim());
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

  static String? sanitizeBranchId(String? rawBranchId) {
    final v = (rawBranchId ?? '').trim();
    if (v.isEmpty) return null;
    final lower = v.toLowerCase();
    if (lower.startsWith('all') || lower == '__all__' || lower == 'null') {
      return null;
    }
    return v;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParams]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath');
    if (queryParams == null || queryParams.isEmpty) return uri;
    final filtered = <String, String>{};
    queryParams.forEach((k, v) {
      if (v.trim().isNotEmpty) filtered[k] = v;
    });
    return uri.replace(queryParameters: filtered.isEmpty ? null : filtered);
  }

  Future<dynamic> getRaw(
    String path, {
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParams,
  }) {
    return _request(
      'GET',
      path,
      accountEmail: accountEmail,
      branchId: branchId,
      queryParams: queryParams,
      unwrapData: false,
    );
  }

  Future<dynamic> get(
    String path, {
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParams,
  }) {
    return _request(
      'GET',
      path,
      accountEmail: accountEmail,
      branchId: branchId,
      queryParams: queryParams,
    );
  }

  Future<dynamic> post(
    String path, {
    String? accountEmail,
    String? branchId,
    Map<String, dynamic>? body,
  }) {
    return _request(
      'POST',
      path,
      accountEmail: accountEmail,
      branchId: branchId,
      body: body,
    );
  }

  Future<dynamic> put(
    String path, {
    String? accountEmail,
    String? branchId,
    Map<String, dynamic>? body,
  }) {
    return _request(
      'PUT',
      path,
      accountEmail: accountEmail,
      branchId: branchId,
      body: body,
    );
  }

  Future<dynamic> delete(
    String path, {
    String? accountEmail,
    String? branchId,
  }) {
    return _request(
      'DELETE',
      path,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<dynamic> _request(
    String method,
    String path, {
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParams,
    Map<String, dynamic>? body,
    bool unwrapData = true,
  }) async {
    final token = await _tokenResolver(accountEmail);
    if (token == null || token.trim().isEmpty) {
      throw const SalesInvoiceApiException(
        statusCode: 401,
        errorCode: 'MISSING_TOKEN',
        message: 'Authentication session expired. Please sign in again.',
      );
    }

    final cleanBranch = sanitizeBranchId(branchId);
    final headers = <String, String>{
      'Authorization': 'Bearer ${token.trim()}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'x-branch-id': ?cleanBranch,
    };

    final uri = _buildUri(path, queryParams);
    final sw = Stopwatch()..start();

    if (kDebugMode) {
      debugPrint(
        '[SALES INVOICE API REQUEST] $method $uri (branch: ${cleanBranch ?? 'all'})',
      );
    }

    try {
      late http.Response response;
      final encodedBody = body != null ? json.encode(body) : null;

      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(timeout);
          break;
        case 'POST':
          response = await _client
              .post(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        case 'PUT':
          response = await _client
              .put(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        case 'DELETE':
          response = await _client.delete(uri, headers: headers).timeout(timeout);
          break;
        default:
          throw SalesInvoiceApiException(
            statusCode: 405,
            errorCode: 'UNSUPPORTED_METHOD',
            message: 'Unsupported HTTP method: $method',
          );
      }

      sw.stop();
      if (kDebugMode) {
        debugPrint(
          '[SALES INVOICE API RESPONSE] $method $uri | Status: ${response.statusCode} | ${sw.elapsedMilliseconds}ms',
        );
      }

      return _parseResponse(response, method, uri, unwrapData: unwrapData);
    } on TimeoutException {
      throw const SalesInvoiceApiException(
        statusCode: 408,
        errorCode: 'TIMEOUT',
        message: 'Sales Invoice request timed out. Please retry.',
      );
    } on SocketException {
      throw const SalesInvoiceApiException(
        statusCode: 503,
        errorCode: 'NETWORK_ERROR',
        message: 'Unable to reach Cliks Business server. Check your connection.',
      );
    } on SalesInvoiceApiException {
      rethrow;
    } catch (e) {
      throw SalesInvoiceApiException(
        statusCode: 500,
        errorCode: 'CLIENT_ERROR',
        message: 'Unexpected Sales Invoice client error: $e',
      );
    }
  }

  dynamic _parseResponse(
    http.Response response,
    String method,
    Uri uri, {
    bool unwrapData = true,
  }) {
    final status = response.statusCode;
    dynamic decoded;
    if (response.body.trim().isNotEmpty) {
      try {
        decoded = json.decode(response.body);
      } catch (_) {
        decoded = response.body;
      }
    }

    if (status >= 200 && status < 300) {
      if (decoded is Map) {
        final success = decoded['success'];
        if (success == false) {
          final msg = decoded['message']?.toString().trim().isNotEmpty == true
              ? decoded['message'].toString()
              : 'Sales Invoice request failed.';
          throw SalesInvoiceApiException(
            statusCode: status,
            errorCode: decoded['error']?.toString(),
            message: msg,
          );
        }
        if (unwrapData) {
          return decoded.containsKey('data') ? decoded['data'] : decoded;
        }
        return decoded;
      }
      return decoded;
    }

    String msg = 'Request failed with HTTP $status';
    String? errCode;
    if (decoded is Map) {
      errCode = decoded['error']?.toString();
      final m = decoded['message']?.toString().trim();
      if (m != null && m.isNotEmpty) msg = m;
    } else if (status == 401) {
      msg = 'Authentication failed (HTTP 401). Please sign in again.';
    } else if (status == 404) {
      msg = 'Endpoint not found ($method ${uri.path}).';
    }

    if (kDebugMode) {
      debugPrint('[SALES INVOICE API ERROR] $method $uri | Status: $status | $msg');
    }

    throw SalesInvoiceApiException(
      statusCode: status,
      errorCode: errCode,
      message: msg,
    );
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../../../core/network/token_service.dart';

class AccountingApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const AccountingApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;

  @override
  String toString() => 'AccountingApiException($statusCode, $errorCode): $message';
}

typedef AccountingTokenResolver = Future<String?> Function(String? accountEmail);

/// Centralized HTTP client for Books -> Finance -> Accounting APIs.
/// Uses `https://api.cliksbusiness.com/api/v1` (or `CLIKS_BOOKS_API_URL` override),
/// attaches `Authorization`, `Content-Type`, `Accept`, and optional `x-branch-id`,
/// and enforces standard envelope parsing without ever logging tokens.
class AccountingApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final String baseUrl;
  final http.Client _client;
  final AccountingTokenResolver _tokenResolver;
  final Duration timeout;

  AccountingApiService({
    String? baseUrl,
    http.Client? client,
    AccountingTokenResolver? tokenResolver,
    this.timeout = const Duration(seconds: 20),
  })  : baseUrl = (baseUrl ?? defaultBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _tokenResolver = tokenResolver ?? _defaultTokenResolver;

  static Future<String?> _defaultTokenResolver(String? accountEmail) async {
    final normalizedEmail = (accountEmail ?? '').trim().toLowerCase();
    if (normalizedEmail.isNotEmpty) {
      final cliksToken = await TokenService.getCliksAccessToken(normalizedEmail);
      if (cliksToken != null && TokenService.isValidJwt(cliksToken)) {
        return cliksToken;
      }
      final accountToken = await TokenService.getTokenForAccount(normalizedEmail);
      if (accountToken != null && accountToken.isNotEmpty) {
        return accountToken;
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
      throw AccountingApiException(
        statusCode: response.statusCode,
        message: _friendlyHttpError(response.statusCode),
      );
    }

    dynamic decoded;
    try {
      decoded = json.decode(raw);
    } catch (_) {
      throw AccountingApiException(
        statusCode: response.statusCode,
        message: 'Invalid server response format.',
        errorCode: 'INVALID_JSON',
      );
    }

    if (decoded is Map<String, dynamic>) {
      final isSuccessFlag = decoded['success'];
      if (response.statusCode >= 400 || isSuccessFlag == false) {
        throw AccountingApiException(
          statusCode: response.statusCode >= 400 ? response.statusCode : 400,
          message: decoded['message']?.toString() ?? _friendlyHttpError(response.statusCode),
          errorCode: decoded['error']?.toString(),
        );
      }
      if (decoded.containsKey('data')) {
        return decoded['data'];
      }
      return decoded;
    }

    if (response.statusCode >= 400) {
      throw AccountingApiException(
        statusCode: response.statusCode,
        message: _friendlyHttpError(response.statusCode),
      );
    }
    return decoded;
  }

  String _friendlyHttpError(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Invalid accounting request parameters.';
      case 401:
        return 'Session expired. Please sign in again.';
      case 403:
        return 'Access denied for this business or branch.';
      case 404:
        return 'Accounting resource not found.';
      case 422:
        return 'Validation failed. Please check your input.';
      default:
        if (statusCode >= 500) {
          return 'Server error ($statusCode). Please try again.';
        }
        return 'Request failed ($statusCode).';
    }
  }

  Future<dynamic> _execute(Future<http.Response> Function() requestFn) async {
    try {
      final response = await requestFn().timeout(timeout);
      return _parseEnvelope(response);
    } on AccountingApiException {
      rethrow;
    } on SocketException {
      throw const AccountingApiException(
        statusCode: 0,
        message: 'Network unavailable. Check your internet connection.',
        errorCode: 'NETWORK_ERROR',
      );
    } on TimeoutException {
      throw const AccountingApiException(
        statusCode: 408,
        message: 'Request timed out. Please try again.',
        errorCode: 'TIMEOUT',
      );
    } on http.ClientException catch (e) {
      throw AccountingApiException(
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
    return _execute(() => _client.get(uri, headers: headers));
  }

  Future<dynamic> post(
    String endpoint, {
    required Map<String, dynamic> body,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(endpoint);
    final headers = await _buildHeaders(accountEmail: accountEmail, branchId: branchId);
    return _execute(() => _client.post(uri, headers: headers, body: json.encode(body)));
  }

  Future<dynamic> put(
    String endpoint, {
    required Map<String, dynamic> body,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(endpoint);
    final headers = await _buildHeaders(accountEmail: accountEmail, branchId: branchId);
    return _execute(() => _client.put(uri, headers: headers, body: json.encode(body)));
  }

  Future<dynamic> delete(
    String endpoint, {
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(endpoint);
    final headers = await _buildHeaders(accountEmail: accountEmail, branchId: branchId);
    return _execute(() => _client.delete(uri, headers: headers));
  }
}

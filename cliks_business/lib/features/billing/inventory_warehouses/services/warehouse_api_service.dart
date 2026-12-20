import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/cliks_auth_service.dart';

class WarehouseApiException implements Exception {
  final int statusCode;
  final String message;
  final String? code;

  const WarehouseApiException({
    required this.statusCode,
    required this.message,
    this.code,
  });

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => message;
}

typedef WarehouseTokenResolver = Future<String?> Function(String? accountEmail);

class WarehouseApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final http.Client _client;
  final WarehouseTokenResolver _tokenResolver;
  final bool _usesDefaultAuth;
  final String _baseUrl;

  WarehouseApiService({
    http.Client? client,
    WarehouseTokenResolver? tokenResolver,
    String? baseUrl,
  })  : _client = client ?? http.Client(),
        _usesDefaultAuth = tokenResolver == null,
        _tokenResolver = tokenResolver ?? _defaultTokenResolver,
        _baseUrl = (baseUrl ?? defaultBaseUrl).replaceAll(RegExp(r'/+$'), '');

  static Future<String?> _defaultTokenResolver(String? accountEmail) {
    return CliksAuthService.instance.ensureValidCliksToken(
      accountEmail: accountEmail,
    );
  }

  static String? sanitizeBranchId(String? rawBranch) {
    final t = (rawBranch ?? '').trim();
    if (t.isEmpty ||
        t.toLowerCase().contains('all showroom') ||
        t.toLowerCase().contains('all branch')) {
      return null;
    }
    final digitsOnly = RegExp(r'^\d+$');
    if (digitsOnly.hasMatch(t)) return t;
    final numericPrefix = RegExp(r'^branch-(\d+)$').firstMatch(t);
    if (numericPrefix != null) return numericPrefix.group(1);
    return t;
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

    final cleanBranch = sanitizeBranchId(branchId);
    if (cleanBranch != null) {
      headers['x-branch-id'] = cleanBranch;
    }

    return headers;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParams]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$_baseUrl$normalizedPath');
    if (queryParams == null || queryParams.isEmpty) return uri;
    return uri.replace(
      queryParameters: {
        ...uri.queryParameters,
        ...queryParams,
      },
    );
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParams,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(path, queryParams);
    return _execute(
      'GET',
      uri,
      accountEmail,
      branchId,
      (h) => _client.get(uri, headers: h),
    );
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParams,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(path, queryParams);
    return _execute(
      'POST',
      uri,
      accountEmail,
      branchId,
      (h) => _client.post(
        uri,
        headers: h,
        body: jsonEncode(body ?? const {}),
      ),
    );
  }

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(path);
    return _execute(
      'PUT',
      uri,
      accountEmail,
      branchId,
      (h) => _client.put(
        uri,
        headers: h,
        body: jsonEncode(body ?? const {}),
      ),
    );
  }

  Future<dynamic> delete(
    String path, {
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(path);
    return _execute(
      'DELETE',
      uri,
      accountEmail,
      branchId,
      (h) => _client.delete(uri, headers: h),
    );
  }

  Future<dynamic> _execute(
    String method,
    Uri uri,
    String? accountEmail,
    String? branchId,
    Future<http.Response> Function(Map<String, String> headers) send,
  ) async {
    var headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final sw = Stopwatch()..start();
    try {
      var resp = await send(headers).timeout(const Duration(seconds: 20));
      if (resp.statusCode == 401 && _usesDefaultAuth) {
        final refreshed = await CliksAuthService.instance.refreshCliksSession(
          accountEmail: accountEmail,
        );
        if (refreshed != null && refreshed.isNotEmpty) {
          headers = {
            ...headers,
            'Authorization': 'Bearer $refreshed',
          };
          resp = await send(headers).timeout(const Duration(seconds: 20));
        }
      }
      sw.stop();
      if (kDebugMode) {
        debugPrint(
          '[WAREHOUSE API] $method $uri | Status: ${resp.statusCode} | ${sw.elapsedMilliseconds}ms',
        );
      }

      dynamic decoded;
      if (resp.body.trim().isNotEmpty) {
        try {
          decoded = jsonDecode(resp.body);
        } catch (_) {
          decoded = resp.body;
        }
      }

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        if (decoded is Map && decoded['success'] == false) {
          throw WarehouseApiException(
            statusCode: resp.statusCode,
            message: _extractErrorMessage(decoded, resp.statusCode),
            code: _extractErrorCode(decoded),
          );
        }
        return decoded;
      }

      throw WarehouseApiException(
        statusCode: resp.statusCode,
        message: _extractErrorMessage(decoded, resp.statusCode),
        code: _extractErrorCode(decoded),
      );
    } on WarehouseApiException {
      rethrow;
    } catch (e) {
      throw WarehouseApiException(
        statusCode: 0,
        message: 'Network error while reaching warehouse server: $e',
      );
    }
  }

  String _extractErrorMessage(dynamic decoded, int statusCode) {
    if (decoded is Map) {
      if (decoded['error'] is Map && decoded['error']['message'] != null) {
        return decoded['error']['message'].toString();
      }
      if (decoded['message'] != null &&
          decoded['message'].toString().isNotEmpty) {
        return decoded['message'].toString();
      }
      if (decoded['error'] is String &&
          decoded['error'].toString().isNotEmpty) {
        return decoded['error'].toString();
      }
    }
    if (statusCode == 401 || statusCode == 403) {
      return 'Session expired or unauthorized. Please log in again.';
    }
    if (statusCode == 404) {
      return 'Requested warehouse resource or route was not found (HTTP 404).';
    }
    return 'Warehouse API request failed (HTTP $statusCode).';
  }

  String? _extractErrorCode(dynamic decoded) {
    if (decoded is Map) {
      if (decoded['error'] is Map && decoded['error']['code'] != null) {
        return decoded['error']['code'].toString();
      }
      if (decoded['error'] is String) return decoded['error'].toString();
    }
    return null;
  }
}

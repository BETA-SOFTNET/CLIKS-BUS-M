import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/token_service.dart';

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
  final String _baseUrl;

  WarehouseApiService({
    http.Client? client,
    WarehouseTokenResolver? tokenResolver,
    String? baseUrl,
  })  : _client = client ?? http.Client(),
        _tokenResolver = tokenResolver ?? _defaultTokenResolver,
        _baseUrl = (baseUrl ?? defaultBaseUrl).replaceAll(RegExp(r'/+$'), '');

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
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return _execute('GET', uri, () => _client.get(uri, headers: headers));
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParams,
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri(path, queryParams);
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return _execute(
      'POST',
      uri,
      () => _client.post(
        uri,
        headers: headers,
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
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return _execute(
      'PUT',
      uri,
      () => _client.put(
        uri,
        headers: headers,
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
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return _execute('DELETE', uri, () => _client.delete(uri, headers: headers));
  }

  Future<dynamic> _execute(
    String method,
    Uri uri,
    Future<http.Response> Function() send,
  ) async {
    final sw = Stopwatch()..start();
    try {
      final resp = await send().timeout(const Duration(seconds: 20));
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

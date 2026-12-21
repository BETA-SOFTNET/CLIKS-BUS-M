import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/network/cliks_auth_service.dart';
import '../models/barcode_models.dart';

class BarcodeApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const BarcodeApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  @override
  String toString() =>
      'BarcodeApiException(status: $statusCode, code: $errorCode, message: $message)';
}

typedef BarcodeTokenResolver = Future<String?> Function(String? accountEmail);

class _CachedBarcodeProductsEntry {
  final String? etag;
  final BarcodeProductsPageResult result;

  const _CachedBarcodeProductsEntry({
    this.etag,
    required this.result,
  });
}

class BarcodeApiService {
  static const String _defaultBaseUrl = String.fromEnvironment(
    'CLIKS_API_BASE_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final String baseUrl;
  final http.Client _client;
  final BarcodeTokenResolver _tokenResolver;
  final bool _usesDefaultAuth;
  final Duration timeout;

  /// Cache keyed strictly by "`<accountEmail>|<branchId>`" to guarantee
  /// account and branch isolation for HTTP 304 responses.
  final Map<String, _CachedBarcodeProductsEntry> _productsCache = {};

  BarcodeApiService({
    String? baseUrl,
    http.Client? client,
    BarcodeTokenResolver? tokenResolver,
    this.timeout = const Duration(seconds: 20),
  })  : baseUrl = (baseUrl ?? _defaultBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _tokenResolver = tokenResolver ?? _defaultTokenResolver,
        _usesDefaultAuth = tokenResolver == null;

  static Future<String?> _defaultTokenResolver(String? accountEmail) {
    return CliksAuthService.instance.ensureValidCliksToken(
      accountEmail: accountEmail,
    );
  }

  String _cacheKey(String? accountEmail, String? branchId) {
    final acct = (accountEmail ?? '').trim().toLowerCase();
    final br = (branchId ?? '').trim();
    return '$acct|${br.isEmpty ? 'All Showrooms' : br}';
  }

  void clearCache() => _productsCache.clear();

  void invalidateCacheForContext({
    String? accountEmail,
    String? branchId,
  }) {
    _productsCache.remove(_cacheKey(accountEmail, branchId));
  }

  Future<Map<String, String>> _buildHeaders({
    String? accountEmail,
    String? branchId,
    String? ifNoneMatch,
    bool forceNoCache = false,
  }) async {
    final token = await _tokenResolver(accountEmail);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${token.trim()}';
    }
    final cleanBranch = branchId?.trim();
    if (cleanBranch != null &&
        cleanBranch.isNotEmpty &&
        cleanBranch != 'All Showrooms') {
      headers['x-branch-id'] = cleanBranch;
    }
    if (ifNoneMatch != null && ifNoneMatch.isNotEmpty && !forceNoCache) {
      headers['If-None-Match'] = ifNoneMatch;
    }
    if (forceNoCache) {
      headers['Cache-Control'] = 'no-cache, no-store';
      headers['Pragma'] = 'no-cache';
    }
    return headers;
  }

  Uri _buildUri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalized');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  Future<http.Response> _sendWithAuthRetry(
    String method,
    Uri uri, {
    String? accountEmail,
    String? branchId,
    String? ifNoneMatch,
    bool forceNoCache = false,
    required Future<http.Response> Function(Map<String, String> headers) fn,
  }) async {
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
      ifNoneMatch: ifNoneMatch,
      forceNoCache: forceNoCache,
    );
    final sw = Stopwatch()..start();
    final hasAuth = headers.containsKey('Authorization');
    final branch = headers['x-branch-id'];
    debugPrint(
      '[BARCODE API REQUEST] $method $uri (auth: $hasAuth${branch != null ? ', branch: $branch' : ''})',
    );
    try {
      var response = await fn(headers).timeout(timeout);
      if (response.statusCode == 401 && _usesDefaultAuth) {
        final refreshed = await CliksAuthService.instance.refreshCliksSession(
          accountEmail: accountEmail,
        );
        if (refreshed != null && refreshed.isNotEmpty) {
          final retryHeaders = {
            ...headers,
            'Authorization': 'Bearer $refreshed',
          };
          debugPrint('[BARCODE API RETRY] $method $uri (retry_count=1)');
          response = await fn(retryHeaders).timeout(timeout);
        }
      }
      sw.stop();
      debugPrint(
        '[BARCODE API RESPONSE] $method $uri | Status: ${response.statusCode} | ${sw.elapsedMilliseconds}ms',
      );
      return response;
    } on TimeoutException {
      throw const BarcodeApiException(
        statusCode: 408,
        message: 'Request timed out. Please try again.',
        errorCode: 'TIMEOUT',
      );
    } on SocketException {
      throw const BarcodeApiException(
        statusCode: 0,
        message: 'Network error. Please check your internet connection.',
        errorCode: 'NETWORK_ERROR',
      );
    }
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    final rawBody = response.body.trim();
    if (rawBody.isEmpty) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return <String, dynamic>{};
      }
      throw BarcodeApiException(
        statusCode: response.statusCode,
        message: 'Request failed with HTTP ${response.statusCode}',
      );
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(rawBody);
    } catch (_) {
      throw BarcodeApiException(
        statusCode: response.statusCode,
        message: 'Invalid server response format (HTTP ${response.statusCode})',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String msg = 'Request failed with HTTP ${response.statusCode}';
      String? code;
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map && err['message'] != null) {
          msg = err['message'].toString();
          code = err['code']?.toString();
        } else if (decoded['message'] != null) {
          msg = decoded['message'].toString();
        }
        code ??= decoded['code']?.toString();
      }
      throw BarcodeApiException(
        statusCode: response.statusCode,
        message: msg,
        errorCode: code,
      );
    }

    if (decoded is Map<String, dynamic>) {
      if (decoded['success'] == false) {
        throw BarcodeApiException(
          statusCode: response.statusCode,
          message:
              decoded['message']?.toString() ?? 'Barcode API request failed',
        );
      }
      return decoded;
    }
    if (decoded is List) {
      return {'success': true, 'data': decoded};
    }
    throw BarcodeApiException(
      statusCode: response.statusCode,
      message: 'Unexpected response payload structure',
    );
  }

  BarcodeProductsPageResult _parseProductsEnvelope(
    Map<String, dynamic> envelope, {
    required int limit,
    bool fromCache304 = false,
  }) {
    final rawData = envelope['data'] ?? envelope['products'] ?? envelope['items'];
    if (rawData is! List) {
      throw const BarcodeApiException(
        statusCode: 200,
        message: 'Unexpected products list format from server.',
      );
    }
    final products = rawData
        .whereType<Map>()
        .map((e) => BarcodeProductModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final pagination = envelope['pagination'];
    int? totalCount;
    if (pagination is Map) {
      final rawTotal = pagination['total'] ?? pagination['totalCount'];
      if (rawTotal is int) {
        totalCount = rawTotal;
      } else if (rawTotal != null) {
        totalCount = int.tryParse(rawTotal.toString());
      }
    } else if (envelope['total'] != null) {
      totalCount = int.tryParse(envelope['total'].toString());
    }

    final hasMore = (totalCount != null && products.length < totalCount) ||
        products.length >= limit;

    return BarcodeProductsPageResult(
      products: products,
      totalCount: totalCount,
      hasMore: hasMore,
      fromCache304: fromCache304,
    );
  }

  /// Fetches real inventory products for the active account & branch.
  /// Handles HTTP 304 Not Modified safely per account+branch context.
  Future<BarcodeProductsPageResult> getProducts({
    String? accountEmail,
    String? branchId,
    int limit = 500,
    bool forceRefresh = false,
  }) async {
    final key = _cacheKey(accountEmail, branchId);
    final cached = _productsCache[key];
    final uri = _buildUri('/products', {'limit': '$limit'});

    var response = await _sendWithAuthRetry(
      'GET',
      uri,
      accountEmail: accountEmail,
      branchId: branchId,
      ifNoneMatch: forceRefresh ? null : cached?.etag,
      forceNoCache: forceRefresh,
      fn: (headers) => _client.get(uri, headers: headers),
    );

    if (response.statusCode == 304) {
      if (cached != null) {
        return cached.result.copyWith(fromCache304: true);
      }
      // Browser/proxy returned 304 without a matching local cache entry for
      // this account+branch: perform one unconditional refetch.
      final freshUri = _buildUri('/products', {
        'limit': '$limit',
        '_ts': '${DateTime.now().millisecondsSinceEpoch}',
      });
      response = await _sendWithAuthRetry(
        'GET',
        freshUri,
        accountEmail: accountEmail,
        branchId: branchId,
        forceNoCache: true,
        fn: (headers) => _client.get(freshUri, headers: headers),
      );
      if (response.statusCode == 304) {
        throw const BarcodeApiException(
          statusCode: 304,
          message:
              'Received 304 Not Modified without cached product data after retry.',
        );
      }
    }

    final envelope = _decodeObject(response);
    final result = _parseProductsEnvelope(envelope, limit: limit);
    final etag = response.headers['etag'] ?? response.headers['ETag'];
    _productsCache[key] = _CachedBarcodeProductsEntry(
      etag: etag,
      result: result,
    );
    return result;
  }

  /// Triggers backend barcode backfilling for products missing a barcode.
  Future<BarcodeBackfillResult> backfillMissingBarcodes({
    String? accountEmail,
    String? branchId,
  }) async {
    final uri = _buildUri('/products/backfill-barcodes');
    final response = await _sendWithAuthRetry(
      'POST',
      uri,
      accountEmail: accountEmail,
      branchId: branchId,
      fn: (headers) => _client.post(uri, headers: headers, body: '{}'),
    );
    final envelope = _decodeObject(response);
    invalidateCacheForContext(accountEmail: accountEmail, branchId: branchId);
    return BarcodeBackfillResult.fromJson(envelope);
  }

  /// Assigns or updates a barcode for a single product via
  /// `POST /api/v1/products/:id/barcodes`.
  Future<BarcodeAssignResult> assignProductBarcode({
    required String productId,
    required String barcode,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanId = productId.trim();
    final cleanCode = barcode.trim();
    if (cleanId.isEmpty) {
      throw const BarcodeApiException(
        statusCode: 400,
        message: 'Select a product before saving a barcode.',
      );
    }
    if (cleanCode.isEmpty) {
      throw const BarcodeApiException(
        statusCode: 400,
        message: 'Enter a barcode value before saving.',
      );
    }
    final uri = _buildUri('/products/$cleanId/barcodes');
    final response = await _sendWithAuthRetry(
      'POST',
      uri,
      accountEmail: accountEmail,
      branchId: branchId,
      fn: (headers) => _client.post(
        uri,
        headers: headers,
        body: jsonEncode({'barcode': cleanCode}),
      ),
    );
    final envelope = _decodeObject(response);
    invalidateCacheForContext(accountEmail: accountEmail, branchId: branchId);
    return BarcodeAssignResult.fromJson(envelope);
  }
}

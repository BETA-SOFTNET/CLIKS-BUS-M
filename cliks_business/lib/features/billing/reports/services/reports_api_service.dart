import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/network/cliks_auth_service.dart';
import '../models/reports_models.dart';

class ReportsApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const ReportsApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  @override
  String toString() =>
      'ReportsApiException(status: $statusCode, code: $errorCode, message: $message)';
}

typedef ReportsTokenResolver = Future<String?> Function(String? accountEmail);

class ReportsApiService {
  static const String _defaultBaseUrl = String.fromEnvironment(
    'CLIKS_API_BASE_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final String baseUrl;
  final http.Client _client;
  final ReportsTokenResolver _tokenResolver;
  final bool _usesDefaultAuth;
  final Duration timeout;

  /// Account-, branch-, and query-scoped cache.
  final Map<String, dynamic> _cache = {};

  ReportsApiService({
    String? baseUrl,
    http.Client? client,
    ReportsTokenResolver? tokenResolver,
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

  String _contextPrefix(String? accountEmail, String? branchId) {
    final acct = (accountEmail ?? '').trim().toLowerCase();
    final br = (branchId ?? '').trim();
    return '$acct|${br.isEmpty ? 'All Showrooms' : br}';
  }

  void clearCache() => _cache.clear();

  void invalidateContext({String? accountEmail, String? branchId}) {
    final prefix = _contextPrefix(accountEmail, branchId);
    _cache.removeWhere((k, _) => k.startsWith('$prefix|'));
  }

  Future<Map<String, String>> _buildHeaders({
    String? accountEmail,
    String? branchId,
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
    return headers;
  }

  Uri _buildUri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalized');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  Future<dynamic> _get(
    String path, {
    Map<String, String>? query,
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final uri = _buildUri(path, query);
    final cacheKey = '${_contextPrefix(accountEmail, branchId)}|$uri';
    if (!forceRefresh && _cache.containsKey(cacheKey)) {
      return _cache[cacheKey];
    }

    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final sw = Stopwatch()..start();
    final hasAuth = headers.containsKey('Authorization');
    final branch = headers['x-branch-id'];
    debugPrint(
      '[REPORTS API REQUEST] GET $uri (auth: $hasAuth${branch != null ? ', branch: $branch' : ''})',
    );

    try {
      var response = await _client.get(uri, headers: headers).timeout(timeout);
      if (response.statusCode == 401 && _usesDefaultAuth) {
        final refreshed = await CliksAuthService.instance.refreshCliksSession(
          accountEmail: accountEmail,
        );
        if (refreshed != null && refreshed.isNotEmpty) {
          final retryHeaders = {
            ...headers,
            'Authorization': 'Bearer $refreshed',
          };
          debugPrint('[REPORTS API RETRY] GET $uri (retry_count=1)');
          response =
              await _client.get(uri, headers: retryHeaders).timeout(timeout);
        }
      }
      sw.stop();
      debugPrint(
        '[REPORTS API RESPONSE] GET $uri | Status: ${response.statusCode} | ${sw.elapsedMilliseconds}ms',
      );
      final parsed = _parseEnvelope(response);
      _cache[cacheKey] = parsed;
      return parsed;
    } on ReportsApiException catch (e) {
      sw.stop();
      debugPrint(
        '[REPORTS API ERROR] GET $uri | Status: ${e.statusCode} | ${e.message}',
      );
      rethrow;
    } on TimeoutException {
      throw const ReportsApiException(
        statusCode: 408,
        message: 'Request timed out. Please try again.',
        errorCode: 'TIMEOUT',
      );
    } on SocketException {
      throw const ReportsApiException(
        statusCode: 0,
        message: 'Network error. Please check your internet connection.',
        errorCode: 'NETWORK_ERROR',
      );
    } catch (e) {
      throw ReportsApiException(
        statusCode: 0,
        message: 'Unexpected reports API error: $e',
      );
    }
  }

  dynamic _parseEnvelope(http.Response response) {
    final raw = response.body.trim();
    if (raw.isEmpty) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return <String, dynamic>{};
      }
      throw ReportsApiException(
        statusCode: response.statusCode,
        message: 'Unable to load this report (HTTP ${response.statusCode}).',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw ReportsApiException(
        statusCode: response.statusCode,
        message: 'Invalid server response format (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String msg = 'Unable to load this report. Please try again.';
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
      throw ReportsApiException(
        statusCode: response.statusCode,
        message: msg,
        errorCode: code,
      );
    }

    if (decoded is Map<String, dynamic>) {
      if (decoded['success'] == false) {
        throw ReportsApiException(
          statusCode: response.statusCode,
          message: decoded['message']?.toString() ??
              'Unable to load this report. Please try again.',
        );
      }
      return decoded.containsKey('data') ? decoded['data'] : decoded;
    }
    return decoded;
  }

  List<Map<String, dynamic>> extractList(dynamic data) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (data is Map) {
      for (final key in const [
        'items',
        'rows',
        'records',
        'invoices',
        'purchases',
        'stocks',
        'products',
        'warehouses',
        'transactions',
        'payments',
        'reconciliations',
        'data',
      ]) {
        final nested = data[key];
        if (nested is List) {
          return nested
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    }
    return const [];
  }

  Map<String, dynamic> extractMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const {};
  }

  // ── 1. DASHBOARD SUMMARY ──
  Future<ReportsDashboardSummary> getDashboardSummary({
    String? accountEmail,
    String? branchId,
    String period = 'financial_year',
    String? fromDate,
    String? toDate,
    bool forceRefresh = false,
  }) async {
    final cleanBranch = branchId?.trim();
    final qp = <String, String>{'period': period};
    if (fromDate != null && fromDate.trim().isNotEmpty) {
      qp['from_date'] = fromDate.trim();
    }
    if (toDate != null && toDate.trim().isNotEmpty) {
      qp['to_date'] = toDate.trim();
    }
    if (cleanBranch != null &&
        cleanBranch.isNotEmpty &&
        cleanBranch != 'All Showrooms') {
      qp['branch_id'] = cleanBranch;
    }
    final data = await _get(
      '/reports/dashboard-summary',
      query: qp,
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return ReportsDashboardSummary.fromJson(extractMap(data));
  }

  // ── 2. SALES REPORTS ──
  Future<List<Map<String, dynamic>>> getSalesReport(
    String fromDate,
    String toDate, {
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/reports/sales',
      query: {'from_date': fromDate, 'to_date': toDate},
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getPartyWiseSales(
    String fromDate,
    String toDate, {
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/reports/sales-by-customer',
      query: {'from_date': fromDate, 'to_date': toDate},
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getItemWiseSales(
    String fromDate,
    String toDate, {
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/reports/sales-by-product',
      query: {'from_date': fromDate, 'to_date': toDate},
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getInvoices({
    String? accountEmail,
    String? branchId,
    int limit = 1000,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/billing/invoices',
      query: {'limit': '$limit'},
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getReturns({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/returns',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  // ── 3. PURCHASE REPORTS ──
  Future<List<Map<String, dynamic>>> getPurchases({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/purchases',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getPendingPurchases({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/purchases/reports/pending',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getSupplierPurchaseReport({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/purchases/reports/supplier',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  // ── 4. STOCK & INVENTORY ──
  Future<List<Map<String, dynamic>>> getStockMovement({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/reports/stock-movement',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getStockSummary({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/stock',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getProducts({
    String? accountEmail,
    String? branchId,
    int limit = 500,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/products',
      query: {'limit': '$limit'},
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  /// `GET /products/reports/top-products`
  Future<List<Map<String, dynamic>>> getTopProducts({
    String? accountEmail,
    String? branchId,
    String? period,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/products/reports/top-products',
      query: {
        if (period != null && period.trim().isNotEmpty) 'period': period.trim(),
      },
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getWarehouses({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/warehouses',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  // ── 5. FINANCE & TAX ──
  Future<Map<String, dynamic>> getProfitLoss(
    String fromDate,
    String toDate, {
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/reports/profit-loss',
      query: {'from_date': fromDate, 'to_date': toDate},
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractMap(data);
  }

  Future<Map<String, dynamic>> getBalanceSheet({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/accounting/balance-sheet',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractMap(data);
  }

  Future<List<Map<String, dynamic>>> getGSTInvoices({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/gst/invoices',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getGSTReconciliations({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/gst/reconciliation',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getPaymentReports({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/payments/reports',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  // ── 6. CRM & PARTIES ──
  Future<List<Map<String, dynamic>>> getCustomers({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/customers',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getSuppliers({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/suppliers',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }

  Future<List<Map<String, dynamic>>> getExpenses({
    String? accountEmail,
    String? branchId,
    bool forceRefresh = false,
  }) async {
    final data = await _get(
      '/expenses',
      accountEmail: accountEmail,
      branchId: branchId,
      forceRefresh: forceRefresh,
    );
    return extractList(data);
  }
}

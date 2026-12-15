import '../models/customer_models.dart';
import '../services/customer_api_service.dart';

class CustomerRepository {
  final CustomerApiService api;

  CustomerRepository({CustomerApiService? api})
      : api = api ?? CustomerApiService();

  Future<PaginatedCustomersResult> fetchCustomersPage({
    int page = 1,
    int limit = 50,
    String search = '',
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = CustomerApiService.sanitizeBranchId(branchId);
    final qp = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (cleanBranch != null) {
      qp['branch_id'] = cleanBranch;
    }
    if (search.trim().isNotEmpty) {
      qp['search'] = search.trim();
    }

    dynamic data;
    try {
      data = await api.get(
        '/customers',
        queryParams: qp,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on CustomerApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      data = await api.get(
        '/crm/customers',
        queryParams: qp,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }

    if (data is List) {
      final list = data
          .whereType<Map>()
          .map((e) => CustomerModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return PaginatedCustomersResult(
        customers: list,
        page: page,
        limit: limit,
        total: list.length,
        totalPages: 1,
      );
    }

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final rawList =
          (map['customers'] ?? map['items'] ?? map['rows'] ?? map['data'] ?? [])
              as dynamic;
      final list = rawList is List
          ? rawList
              .whereType<Map>()
              .map((e) => CustomerModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : <CustomerModel>[];

      final pagination = map['pagination'] is Map
          ? Map<String, dynamic>.from(map['pagination'] as Map)
          : map;
      final total = _parseInt(pagination['total'] ?? pagination['totalCount'], list.length);
      final totalPages = _parseInt(
        pagination['totalPages'] ?? pagination['total_pages'],
        total > 0 ? ((total + limit - 1) ~/ limit) : 1,
      );
      return PaginatedCustomersResult(
        customers: list,
        page: _parseInt(pagination['page'], page),
        limit: _parseInt(pagination['limit'], limit),
        total: total,
        totalPages: totalPages < 1 ? 1 : totalPages,
      );
    }

    return PaginatedCustomersResult(customers: const [], page: page, limit: limit);
  }

  Future<List<CustomerModel>> fetchAllCustomers({
    String search = '',
    String? accountEmail,
    String? branchId,
  }) async {
    final first = await fetchCustomersPage(
      page: 1,
      limit: 50,
      search: search,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (first.totalPages <= 1) return first.customers;

    final all = <CustomerModel>[...first.customers];
    final maxPages = first.totalPages > 50 ? 50 : first.totalPages;
    for (var p = 2; p <= maxPages; p++) {
      final next = await fetchCustomersPage(
        page: p,
        limit: 50,
        search: search,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      if (next.customers.isEmpty) break;
      all.addAll(next.customers);
    }
    return all;
  }

  Future<CustomerModel> createCustomer(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await api.post(
      '/crm/customers',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final inner = map['customer'] is Map
          ? Map<String, dynamic>.from(map['customer'] as Map)
          : map;
      return CustomerModel.fromJson(inner);
    }
    return CustomerModel.fromJson(payload);
  }

  Future<CustomerModel> updateCustomer(
    String id,
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await api.put(
      '/crm/customers/$id',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final inner = map['customer'] is Map
          ? Map<String, dynamic>.from(map['customer'] as Map)
          : map;
      return CustomerModel.fromJson(inner);
    }
    return CustomerModel.fromJson({...payload, 'id': id});
  }

  Future<void> deleteCustomer(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    await api.delete(
      '/crm/customers/$id',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<CustomerLedgerModel> fetchCustomerLedger(
    String customerId, {
    String? fromDate,
    String? toDate,
    String? accountEmail,
    String? branchId,
  }) async {
    final qp = <String, String>{};
    if (fromDate != null && fromDate.trim().isNotEmpty) {
      qp['from_date'] = fromDate.trim();
    }
    if (toDate != null && toDate.trim().isNotEmpty) {
      qp['to_date'] = toDate.trim();
    }
    final data = await api.get(
      '/crm/customers/$customerId/ledger',
      queryParams: qp.isEmpty ? null : qp,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return CustomerLedgerModel.fromJson(customerId, data);
  }

  Future<void> recordCustomerPayment(
    String customerId, {
    required double amount,
    required String paymentType,
    required String paymentMode,
    required String paymentDate,
    String? reference,
    String? notes,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = CustomerApiService.sanitizeBranchId(branchId);
    final payload = <String, dynamic>{
      'amount': amount,
      'payment_type': paymentType,
      'type': paymentType,
      'payment_mode': paymentMode,
      'mode': paymentMode,
      'payment_date': paymentDate,
      'date': paymentDate,
    };
    if (reference != null && reference.trim().isNotEmpty) {
      payload['reference'] = reference.trim();
    }
    if (notes != null && notes.trim().isNotEmpty) {
      payload['notes'] = notes.trim();
    }
    if (cleanBranch != null) {
      payload['branch_id'] = cleanBranch;
    }

    await api.post(
      '/crm/customers/$customerId/payments',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<GstinVerificationModel> verifyGstin(
    String gstin, {
    String? accountEmail,
    String? branchId,
  }) async {
    final normalized = gstin.trim().toUpperCase();
    final data = await api.post(
      '/compliance/verify-gstin',
      body: {'gstin': normalized},
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map) {
      return GstinVerificationModel.fromJson(
        normalized,
        Map<String, dynamic>.from(data),
      );
    }
    return GstinVerificationModel(gstin: normalized);
  }

  /// Read-only dependency: fetches loyalty points indexed strictly by `customer_id`.
  Future<Map<String, int>> fetchLoyaltyPointsMap({
    String? accountEmail,
    String? branchId,
  }) async {
    final map = <String, int>{};
    try {
      final data = await api.get(
        '/loyalty/customers',
        queryParams: const {'page': '1', 'limit': '200'},
        accountEmail: accountEmail,
        branchId: branchId,
      );
      List<dynamic> items = const [];
      if (data is List) {
        items = data;
      } else if (data is Map) {
        final raw = data['customers'] ?? data['items'] ?? data['data'];
        if (raw is List) items = raw;
      }
      for (final item in items.whereType<Map>()) {
        final cid = (item['customer_id'] ?? item['id'] ?? '').toString().trim();
        if (cid.isEmpty) continue;
        final pts = _parseInt(
          item['points_balance'] ?? item['loyalty_points'] ?? item['points'],
          0,
        );
        map[cid] = pts;
      }
    } catch (_) {
      // Optional enrichment: CRM customer list must not fail if loyalty fails.
    }
    return map;
  }

  /// Read-only dependency: fetches billing invoices for Monthly Consolidated Bill,
  /// Aging Buckets, Collection Efficiency, and Top Customer Sales Contribution.
  Future<List<CustomerInvoiceSummaryModel>> fetchBillingInvoices({
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = CustomerApiService.sanitizeBranchId(branchId);
    final qp = <String, String>{'limit': '200'};
    if (cleanBranch != null) {
      qp['branch_id'] = cleanBranch;
    }

    final data = await api.get(
      '/billing/invoices',
      queryParams: qp,
      accountEmail: accountEmail,
      branchId: branchId,
    );

    List<dynamic> rawList = const [];
    if (data is List) {
      rawList = data;
    } else if (data is Map) {
      final raw = data['invoices'] ?? data['items'] ?? data['data'];
      if (raw is List) rawList = raw;
    }
    return rawList
        .whereType<Map>()
        .map((e) => CustomerInvoiceSummaryModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static int _parseInt(dynamic v, int fallback) {
    if (v == null) return fallback;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? fallback;
  }
}

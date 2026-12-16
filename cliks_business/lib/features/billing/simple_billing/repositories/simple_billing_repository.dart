import '../models/simple_billing_models.dart';
import '../services/simple_billing_api_service.dart';

class SimpleBillingRepository {
  final SimpleBillingApiService _api;

  SimpleBillingRepository({SimpleBillingApiService? apiService})
      : _api = apiService ?? SimpleBillingApiService();

  Map<String, String>? _branchQuery({
    String? branchId,
    Map<String, String>? extra,
  }) {
    final qp = <String, String>{};
    final cleanBranch = SimpleBillingApiService.sanitizeBranchId(branchId);
    if (cleanBranch != null) qp['branch_id'] = cleanBranch;
    if (extra != null) {
      extra.forEach((k, v) {
        if (v.trim().isNotEmpty) qp[k] = v.trim();
      });
    }
    return qp.isEmpty ? null : qp;
  }

  List<Map<String, dynamic>> _extractList(
    dynamic raw, [
    List<String> keys = const [],
  ]) {
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (raw is Map) {
      for (final k in keys) {
        if (raw[k] is List) {
          return (raw[k] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
      for (final k in ['data', 'items', 'rows', 'results', 'records']) {
        if (raw[k] is List) {
          return (raw[k] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
      if (raw['data'] is Map) {
        return _extractList(raw['data'], keys);
      }
    }
    return const [];
  }

  // ==================== 1. PRODUCTS & CUSTOMERS ====================

  Future<({List<SimpleBillingProductModel> products, int total})> fetchProducts({
    int page = 1,
    int limit = 50,
    String search = '',
    String? branchId,
    String? accountEmail,
  }) async {
    final decoded = await _api.get(
      '/products',
      branchId: branchId,
      accountEmail: accountEmail,
      unwrapData: false,
      queryParameters: _branchQuery(
        branchId: branchId,
        extra: {
          'page': '$page',
          'limit': '$limit',
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      ),
    );
    final rawList = _extractList(decoded, const ['products']);
    final products = rawList.map(SimpleBillingProductModel.fromJson).toList();
    int total = products.length;
    if (decoded is Map && decoded['meta'] is Map) {
      final t = (decoded['meta'] as Map)['total'];
      if (t is num) total = t.toInt();
    }
    return (products: products, total: total);
  }

  Future<List<SimpleBillingCustomerModel>> fetchCustomers({
    String search = '',
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final data = await _api.get(
        '/customers',
        branchId: branchId,
        accountEmail: accountEmail,
        unwrapData: false,
        queryParameters: _branchQuery(
          branchId: branchId,
          extra: {
            if (search.trim().isNotEmpty) 'search': search.trim(),
          },
        ),
      );
      return _extractList(data, const ['customers', 'items', 'rows'])
          .map(SimpleBillingCustomerModel.fromJson)
          .toList();
    } on SimpleBillingApiException catch (e) {
      if (!e.isNotFound && e.statusCode != 500) rethrow;
      final crmData = await _api.get(
        '/crm/customers',
        branchId: branchId,
        accountEmail: accountEmail,
        unwrapData: false,
        queryParameters: _branchQuery(
          branchId: branchId,
          extra: {
            if (search.trim().isNotEmpty) 'search': search.trim(),
          },
        ),
      );
      return _extractList(crmData, const ['customers', 'items', 'rows'])
          .map(SimpleBillingCustomerModel.fromJson)
          .toList();
    }
  }

  // ==================== 2. ACTIVE CART SESSION ====================

  Future<SimpleBillingSessionModel> fetchSession({
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final data = await _api.get(
        '/billing/simple/session',
        branchId: branchId,
        accountEmail: accountEmail,
        queryParameters: _branchQuery(branchId: branchId),
      );
      if (data is Map) {
        return SimpleBillingSessionModel.fromJson(Map<String, dynamic>.from(data));
      }
      return const SimpleBillingSessionModel();
    } on SimpleBillingApiException catch (e) {
      if (e.isNotFound) return const SimpleBillingSessionModel();
      rethrow;
    }
  }

  Future<void> saveSession({
    required List<SimpleBillingCartItemModel> items,
    String? customerId,
    String? branchId,
    String? accountEmail,
  }) async {
    final normalizedCustId = customerId != null && customerId.isNotEmpty
        ? (int.tryParse(customerId) ?? customerId)
        : null;
    try {
      await _api.post(
        '/billing/simple/session',
        branchId: branchId,
        accountEmail: accountEmail,
        body: {
          'items': items.map((i) => i.toApiJson()).toList(),
          'customer_id': ?normalizedCustId,
        },
      );
    } on SimpleBillingApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  Future<void> clearSession({
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      await _api.delete(
        '/billing/simple/session',
        branchId: branchId,
        accountEmail: accountEmail,
      );
    } on SimpleBillingApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  // ==================== 3. HELD BILLS ====================

  Future<List<SimpleBillingHeldCartModel>> fetchHeldCarts({
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final data = await _api.get(
        '/billing/simple/held-carts',
        branchId: branchId,
        accountEmail: accountEmail,
        queryParameters: _branchQuery(branchId: branchId),
      );
      return _extractList(data, const ['held_carts', 'heldCarts', 'carts'])
          .map(SimpleBillingHeldCartModel.fromJson)
          .toList();
    } on SimpleBillingApiException catch (e) {
      if (e.isNotFound) return const [];
      rethrow;
    }
  }

  Future<String> saveHeldCart({
    required String label,
    String? customerId,
    required List<SimpleBillingCartItemModel> items,
    String? branchId,
    String? accountEmail,
  }) async {
    final normalizedCustId = customerId != null && customerId.isNotEmpty
        ? (int.tryParse(customerId) ?? customerId)
        : null;
    final data = await _api.post(
      '/billing/simple/held-carts',
      branchId: branchId,
      accountEmail: accountEmail,
      body: {
        'label': label,
        'customer_id': ?normalizedCustId,
        'items': items.map((i) => i.toApiJson()).toList(),
      },
    );
    if (data is Map && data['id'] != null) {
      return data['id'].toString();
    }
    return '';
  }

  Future<void> deleteHeldCart({
    required String heldId,
    String? branchId,
    String? accountEmail,
  }) async {
    await _api.delete(
      '/billing/simple/held-carts/$heldId',
      branchId: branchId,
      accountEmail: accountEmail,
    );
  }

  Future<void> clearAllHeldCarts({
    String? branchId,
    String? accountEmail,
  }) async {
    await _api.delete(
      '/billing/simple/held-carts',
      branchId: branchId,
      accountEmail: accountEmail,
    );
  }

  // ==================== 4. SIMPLE BILLING RECORDS ====================

  Future<List<SimpleBillingRecordModel>> fetchRecords({
    int page = 1,
    int limit = 50,
    String search = '',
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.get(
      '/billing/simple/records',
      branchId: branchId,
      accountEmail: accountEmail,
      queryParameters: _branchQuery(
        branchId: branchId,
        extra: {
          'page': '$page',
          'limit': '$limit',
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      ),
    );
    return _extractList(data, const ['records', 'bills'])
        .map(SimpleBillingRecordModel.fromJson)
        .where((r) => r.isSubmittedBill)
        .toList();
  }

  Future<void> deleteRecord({
    required String recordId,
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      await _api.delete(
        '/billing/simple/records/$recordId',
        branchId: branchId,
        accountEmail: accountEmail,
      );
    } on SimpleBillingApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  Future<void> clearAllRecords({
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      await _api.delete(
        '/billing/simple/records',
        branchId: branchId,
        accountEmail: accountEmail,
      );
    } on SimpleBillingApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  Future<SimpleBillingRecordModel> createRecord({
    String? billNo,
    String? customerId,
    required String customerName,
    required String billDate,
    required String paymentMode,
    required double subtotal,
    required double taxTotal,
    required double grandTotal,
    required List<SimpleBillingCartItemModel> items,
    String? branchId,
    String? accountEmail,
  }) async {
    final normalizedCustId = customerId != null && customerId.isNotEmpty
        ? (int.tryParse(customerId) ?? customerId)
        : null;
    final body = <String, dynamic>{
      if (billNo != null && billNo.trim().isNotEmpty) 'bill_no': billNo.trim(),
      'customer_id': ?normalizedCustId,
      'customer_name': customerName,
      'bill_date': billDate,
      'payment_mode': paymentMode,
      'subtotal': double.parse(subtotal.toStringAsFixed(2)),
      'tax_total': double.parse(taxTotal.toStringAsFixed(2)),
      'grand_total': double.parse(grandTotal.toStringAsFixed(2)),
      'items': items.map((i) => i.toApiJson()).toList(),
    };

    final data = await _api.post(
      '/billing/simple/records',
      branchId: branchId,
      accountEmail: accountEmail,
      body: body,
    );

    if (data is Map<String, dynamic>) {
      return SimpleBillingRecordModel.fromJson({
        ...body,
        ...data,
        'items': data['items'] ?? body['items'],
      });
    }
    return SimpleBillingRecordModel.fromJson(body);
  }
}

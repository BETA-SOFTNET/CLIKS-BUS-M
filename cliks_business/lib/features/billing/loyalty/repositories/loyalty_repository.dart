import '../models/loyalty_models.dart';
import '../services/loyalty_api_service.dart';

class PaginatedLoyaltyCustomersResult {
  final List<LoyaltyCustomerModel> customers;
  final int total;
  final int page;
  final int limit;
  final bool hasExplicitTotal;

  const PaginatedLoyaltyCustomersResult({
    required this.customers,
    required this.total,
    required this.page,
    required this.limit,
    this.hasExplicitTotal = false,
  });
}

/// Repository for Books -> Sales -> Loyalty Points endpoints.
class LoyaltyRepository {
  final LoyaltyApiService _api;

  LoyaltyRepository({LoyaltyApiService? api}) : _api = api ?? LoyaltyApiService();

  /// `GET /loyalty/program-settings`
  Future<LoyaltyProgramSettingsModel> fetchProgramSettings({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/loyalty/program-settings',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map) {
      return LoyaltyProgramSettingsModel.fromJson(Map<String, dynamic>.from(data));
    }
    return const LoyaltyProgramSettingsModel();
  }

  /// `PATCH /loyalty/program-settings`
  Future<LoyaltyProgramSettingsModel> updateProgramSettings({
    required LoyaltyProgramSettingsModel settings,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.patch(
      '/loyalty/program-settings',
      accountEmail: accountEmail,
      branchId: branchId,
      body: settings.toPatchPayload(),
    );
    if (data is Map) {
      return LoyaltyProgramSettingsModel.fromJson(Map<String, dynamic>.from(data));
    }
    return settings;
  }

  /// `GET /loyalty/stats`
  Future<LoyaltyStatsModel> fetchStats({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/loyalty/stats',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map) {
      return LoyaltyStatsModel.fromJson(Map<String, dynamic>.from(data));
    }
    return const LoyaltyStatsModel();
  }

  /// `GET /loyalty/customers?search=&tier=&page=1&limit=50`
  Future<PaginatedLoyaltyCustomersResult> fetchCustomersPage({
    String? accountEmail,
    String? branchId,
    String search = '',
    String tier = '',
    int page = 1,
    int limit = 50,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (tier.trim().isNotEmpty && tier.trim().toLowerCase() != 'all vip tiers')
        'tier': tier.trim(),
    };

    final raw = await _api.get(
      '/loyalty/customers',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParams: query,
      unwrapData: false,
    );

    final list = extractLoyaltyJsonList(raw).map(LoyaltyCustomerModel.fromJson).toList();
    int total = list.length;
    bool hasExplicitTotal = false;

    if (raw is Map) {
      final rawTotal = (raw['meta'] is Map ? (raw['meta'] as Map)['total'] : null) ??
          (raw['pagination'] is Map ? (raw['pagination'] as Map)['total'] : null) ??
          raw['total'] ??
          raw['count'];
      if (rawTotal is num) {
        total = rawTotal.toInt();
        hasExplicitTotal = true;
      } else if (rawTotal != null) {
        final parsed = int.tryParse(rawTotal.toString());
        if (parsed != null) {
          total = parsed;
          hasExplicitTotal = true;
        }
      }
    }

    return PaginatedLoyaltyCustomersResult(
      customers: list,
      total: total,
      page: page,
      limit: limit,
      hasExplicitTotal: hasExplicitTotal,
    );
  }

  /// Fetches all pages of `GET /loyalty/customers` so liability & filtering
  /// never calculate from a truncated single page.
  Future<List<LoyaltyCustomerModel>> fetchAllCustomers({
    String? accountEmail,
    String? branchId,
    String search = '',
    String tier = '',
    int limit = 50,
    int maxPages = 20,
  }) async {
    final first = await fetchCustomersPage(
      accountEmail: accountEmail,
      branchId: branchId,
      search: search,
      tier: tier,
      page: 1,
      limit: limit,
    );

    final all = <LoyaltyCustomerModel>[...first.customers];
    final seenIds = <String>{for (final c in all) c.customerId};
    var lastCount = first.customers.length;
    var page = 2;

    while (page <= maxPages &&
        lastCount >= limit &&
        (!first.hasExplicitTotal || all.length < first.total)) {
      final next = await fetchCustomersPage(
        accountEmail: accountEmail,
        branchId: branchId,
        search: search,
        tier: tier,
        page: page,
        limit: limit,
      );
      lastCount = next.customers.length;
      if (next.customers.isEmpty) break;
      var added = false;
      for (final c in next.customers) {
        if (c.customerId.isEmpty || seenIds.add(c.customerId)) {
          all.add(c);
          added = true;
        }
      }
      if (!added) break;
      page++;
    }

    return all;
  }

  /// `POST /loyalty/customers/:customerId/adjust`
  Future<int> adjustCustomerPoints({
    required String customerId,
    required int points,
    required String type,
    required String reason,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/loyalty/customers/$customerId/adjust',
      accountEmail: accountEmail,
      branchId: branchId,
      body: {
        'points': points,
        'type': type,
        'reason': reason,
      },
    );
    if (data is Map && data['points_balance'] != null) {
      final v = data['points_balance'];
      if (v is num) return v.round();
      return int.tryParse(v.toString()) ?? 0;
    }
    return 0;
  }

  /// `GET /loyalty/transactions?customer_id=&page=1&limit=50`
  Future<List<LoyaltyTransactionModel>> fetchTransactions({
    String? accountEmail,
    String? branchId,
    String? customerId,
    int page = 1,
    int limit = 50,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (customerId != null && customerId.trim().isNotEmpty)
        'customer_id': customerId.trim(),
    };
    final data = await _api.get(
      '/loyalty/transactions',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParams: query,
    );
    return extractLoyaltyJsonList(data)
        .map(LoyaltyTransactionModel.fromJson)
        .toList();
  }
}

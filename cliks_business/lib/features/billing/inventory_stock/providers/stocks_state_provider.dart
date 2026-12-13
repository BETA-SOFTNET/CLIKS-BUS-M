import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/stock_models.dart';
import '../repositories/stock_repository.dart';
import '../services/stock_api_service.dart';

final stockApiServiceProvider = Provider<StockApiService>((ref) {
  return StockApiService();
});

final stocksRepositoryProvider = Provider<StockRepository>((ref) {
  return StockRepository(api: ref.watch(stockApiServiceProvider));
});

@immutable
class StocksState {
  final String accountKey;
  final String? branchId;

  final List<StockRecordModel> stocks;
  final List<StockMovementModel> movements;
  final List<StockWarehouseOption> warehouses;
  final Map<String, StockProductMeta> productsById;
  final int totalCatalogProducts;
  final List<StockBatchModel> batches;
  final List<Map<String, dynamic>> completedInvoices;

  final bool isLoadingStocks;
  final bool isLoadingHistory;
  final bool isSubmitting;

  final String? stocksError;
  final String? historyError;

  final String searchQuery;
  final String selectedWarehouseFilter; // 'All Warehouses' or warehouseId
  final String selectedBatchFilter; // All, Expiring Soon, Expired
  final String historySearchQuery;
  final int selectedIntervalDays;

  const StocksState({
    this.accountKey = '',
    this.branchId,
    this.stocks = const [],
    this.movements = const [],
    this.warehouses = const [],
    this.productsById = const {},
    this.totalCatalogProducts = 0,
    this.batches = const [],
    this.completedInvoices = const [],
    this.isLoadingStocks = false,
    this.isLoadingHistory = false,
    this.isSubmitting = false,
    this.stocksError,
    this.historyError,
    this.searchQuery = '',
    this.selectedWarehouseFilter = 'All Warehouses',
    this.selectedBatchFilter = 'All Tracked Batches',
    this.historySearchQuery = '',
    this.selectedIntervalDays = 7,
  });

  double get totalValuation {
    var sum = 0.0;
    for (final s in stocks) {
      final prodCost = productsById[s.productId]?.purchasePrice;
      sum += s.effectiveValuation(prodCost) ?? 0.0;
    }
    return sum;
  }

  int get lowStockAlertsCount {
    var count = 0;
    for (final s in stocks) {
      final isUnlimited = productsById[s.productId]?.isUnlimited ?? false;
      if (!isUnlimited && s.isLowStock) count++;
    }
    return count;
  }

  int get warehousesRegisteredCount {
    if (warehouses.isNotEmpty) {
      return warehouses.where((w) => w.isActive).length;
    }
    return stocks.map((s) => s.warehouseId).where((id) => id.isNotEmpty).toSet().length;
  }

  List<StockMovementModel> get transferMovements =>
      movements.where((m) => m.isTransfer).toList();

  int get inTransitCount =>
      transferMovements.where((m) => m.isInTransit).length;

  int get inTransitQty => transferMovements
      .where((m) => m.isInTransit)
      .fold<int>(0, (s, m) => s + m.quantity);

  List<StockRecordModel> get filteredStocks {
    final q = searchQuery.trim().toLowerCase();
    return stocks.where((s) {
      if (selectedWarehouseFilter != 'All Warehouses' &&
          s.warehouseId != selectedWarehouseFilter &&
          s.warehouseName != selectedWarehouseFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        return s.productName.toLowerCase().contains(q) ||
            s.sku.toLowerCase().contains(q) ||
            s.productId.toLowerCase().contains(q) ||
            s.warehouseName.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  List<StockBatchModel> get filteredBatches {
    final now = DateTime.now();
    return batches.where((b) {
      if (selectedBatchFilter == 'Expiring Soon') return b.isExpiringSoon(now);
      if (selectedBatchFilter == 'Expired') return b.isExpired(now);
      return true;
    }).toList();
  }

  List<ProductDailySalesModel> computeSalesHistory([DateTime? referenceNow]) {
    final now = referenceNow ?? DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final intervalStart =
        todayStart.subtract(Duration(days: selectedIntervalDays - 1));

    // Aggregate current stock per productId
    final stockByProduct = <String, int>{};
    final nameByProduct = <String, String>{};
    final skuByProduct = <String, String>{};
    final unitByProduct = <String, String>{};

    for (final s in stocks) {
      stockByProduct[s.productId] =
          (stockByProduct[s.productId] ?? 0) + s.quantity;
      nameByProduct[s.productId] = s.productName;
      if (s.sku.isNotEmpty) skuByProduct[s.productId] = s.sku;
      unitByProduct[s.productId] =
          productsById[s.productId]?.unit ?? s.unit;
    }

    final dailyQty = <String, int>{};
    final dailyAmt = <String, double>{};
    final intervalQty = <String, int>{};
    final intervalAmt = <String, double>{};
    final customersByProduct = <String, Map<String, ProductCustomerSaleModel>>{};

    for (final inv in completedInvoices) {
      final rawDate = (inv['invoice_date'] ?? inv['date'] ?? inv['created_at'])
          ?.toString();
      final invDate = rawDate != null ? DateTime.tryParse(rawDate) : null;
      if (invDate == null || invDate.isBefore(intervalStart)) continue;

      final isToday = !invDate.isBefore(todayStart);
      final custId = (inv['customer_id'] ?? '').toString();
      final custName = (inv['customer_name'] ??
              (inv['customer'] is Map ? inv['customer']['name'] : '') ??
              'Walk-in Customer')
          .toString();

      final items = inv['items'];
      if (items is! List) continue;

      for (final rawItem in items.whereType<Map>()) {
        final pid = (rawItem['product_id'] ?? '').toString();
        if (pid.isEmpty) continue;
        final qty = ((rawItem['quantity'] ?? rawItem['qty'] ?? 0) as num).toInt();
        final lineTotal =
            ((rawItem['total'] ?? rawItem['amount'] ?? 0) as num).toDouble();

        intervalQty[pid] = (intervalQty[pid] ?? 0) + qty;
        intervalAmt[pid] = (intervalAmt[pid] ?? 0.0) + lineTotal;
        if (isToday) {
          dailyQty[pid] = (dailyQty[pid] ?? 0) + qty;
          dailyAmt[pid] = (dailyAmt[pid] ?? 0.0) + lineTotal;
        }

        final prodCustMap =
            customersByProduct.putIfAbsent(pid, () => {});
        final custKey = custId.isNotEmpty ? custId : custName;
        final prev = prodCustMap[custKey];
        prodCustMap[custKey] = ProductCustomerSaleModel(
          customerId: custId,
          customerName: custName,
          quantity: (prev?.quantity ?? 0) + qty,
          amount: (prev?.amount ?? 0.0) + lineTotal,
          lastOrderDate: invDate,
        );
      }
    }

    final q = historySearchQuery.trim().toLowerCase();
    final productIds = <String>{
      ...stockByProduct.keys,
      ...intervalQty.keys,
    };

    return productIds.map((pid) {
      final pMeta = productsById[pid];
      final name = nameByProduct[pid] ?? pMeta?.name ?? 'Product #$pid';
      final sku = skuByProduct[pid] ?? pMeta?.sku ?? '';
      return ProductDailySalesModel(
        productId: pid,
        productName: name,
        sku: sku,
        currentStock: stockByProduct[pid] ?? 0,
        unit: unitByProduct[pid] ?? pMeta?.unit ?? 'PCS',
        dailyQty: dailyQty[pid] ?? 0,
        dailyAmount: dailyAmt[pid] ?? 0.0,
        intervalQty: intervalQty[pid] ?? 0,
        intervalAmount: intervalAmt[pid] ?? 0.0,
        customers: (customersByProduct[pid]?.values.toList() ?? [])
          ..sort((a, b) => b.amount.compareTo(a.amount)),
      );
    }).where((item) {
      if (q.isEmpty) return true;
      return item.productName.toLowerCase().contains(q) ||
          item.sku.toLowerCase().contains(q);
    }).toList();
  }

  StocksState copyWith({
    String? accountKey,
    String? branchId,
    bool clearBranchId = false,
    List<StockRecordModel>? stocks,
    List<StockMovementModel>? movements,
    List<StockWarehouseOption>? warehouses,
    Map<String, StockProductMeta>? productsById,
    int? totalCatalogProducts,
    List<StockBatchModel>? batches,
    List<Map<String, dynamic>>? completedInvoices,
    bool? isLoadingStocks,
    bool? isLoadingHistory,
    bool? isSubmitting,
    String? stocksError,
    bool clearStocksError = false,
    String? historyError,
    bool clearHistoryError = false,
    String? searchQuery,
    String? selectedWarehouseFilter,
    String? selectedBatchFilter,
    String? historySearchQuery,
    int? selectedIntervalDays,
  }) {
    return StocksState(
      accountKey: accountKey ?? this.accountKey,
      branchId: clearBranchId ? null : (branchId ?? this.branchId),
      stocks: stocks ?? this.stocks,
      movements: movements ?? this.movements,
      warehouses: warehouses ?? this.warehouses,
      productsById: productsById ?? this.productsById,
      totalCatalogProducts: totalCatalogProducts ?? this.totalCatalogProducts,
      batches: batches ?? this.batches,
      completedInvoices: completedInvoices ?? this.completedInvoices,
      isLoadingStocks: isLoadingStocks ?? this.isLoadingStocks,
      isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      stocksError: clearStocksError ? null : (stocksError ?? this.stocksError),
      historyError:
          clearHistoryError ? null : (historyError ?? this.historyError),
      searchQuery: searchQuery ?? this.searchQuery,
      selectedWarehouseFilter:
          selectedWarehouseFilter ?? this.selectedWarehouseFilter,
      selectedBatchFilter: selectedBatchFilter ?? this.selectedBatchFilter,
      historySearchQuery: historySearchQuery ?? this.historySearchQuery,
      selectedIntervalDays: selectedIntervalDays ?? this.selectedIntervalDays,
    );
  }
}

class StocksStateNotifier extends StateNotifier<StocksState> {
  final StockRepository _repo;
  final Ref _ref;
  int _generation = 0;

  StocksStateNotifier(this._repo, this._ref) : super(const StocksState()) {
    _listenToAccountAndBranch();
    _initAndLoad();
  }

  String _currentAccountEmail() =>
      _ref.read(activeAccountProvider).email.trim();

  String? _currentBranchId() => StockApiService.sanitizeBranchId(
        _ref.read(selectedShowroomScopeProvider),
      );

  void _listenToAccountAndBranch() {
    _ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
      if (prev?.email.trim() != next.email.trim() || prev?.id != next.id) {
        _resetAndReload();
      }
    });

    _ref.listen<String?>(selectedShowroomScopeProvider, (prev, next) {
      if (StockApiService.sanitizeBranchId(prev) !=
          StockApiService.sanitizeBranchId(next)) {
        _resetAndReload();
      }
    });
  }

  void _initAndLoad() {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(
      accountKey: email,
      branchId: branch,
      clearBranchId: branch == null,
    );
    Future.microtask(refreshAll);
  }

  void _resetAndReload() {
    _generation++;
    state = StocksState(
      accountKey: _currentAccountEmail(),
      branchId: _currentBranchId(),
    );
    refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadStocks(),
      loadHistory(),
      loadSupportingData(),
    ]);
  }

  Future<void> loadStocks() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(isLoadingStocks: true, clearStocksError: true);

    try {
      final list = await _repo.fetchStocks(
        accountEmail: email,
        branchId: branch,
      );
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        stocks: list,
        isLoadingStocks: false,
        clearStocksError: true,
      );
    } catch (e) {
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        isLoadingStocks: false,
        stocksError: _friendlyError(e),
      );
    }
  }

  Future<void> loadHistory({String? productId, String? warehouseId}) async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(isLoadingHistory: true, clearHistoryError: true);

    try {
      final history = await _repo.fetchStockHistory(
        productId: productId,
        warehouseId: warehouseId,
        accountEmail: email,
        branchId: branch,
      );
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        movements: history,
        isLoadingHistory: false,
        clearHistoryError: true,
      );
    } catch (e) {
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        isLoadingHistory: false,
        historyError: _friendlyError(e),
      );
    }
  }

  Future<void> loadSupportingData() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    final results = await Future.wait([
      _repo.fetchWarehouses(accountEmail: email, branchId: branch),
      _repo.fetchProductsLookup(accountEmail: email, branchId: branch),
      _repo.fetchCompletedInvoices(accountEmail: email, branchId: branch),
    ]);
    if (gen != _generation || !mounted) return;

    final warehouses = results[0] as List<StockWarehouseOption>;
    final prodLookup = results[1] as StockProductsLookupResult;
    final invoices = results[2] as List<Map<String, dynamic>>;

    state = state.copyWith(
      warehouses: warehouses,
      productsById: prodLookup.byId,
      totalCatalogProducts: prodLookup.totalCatalogProducts,
      completedInvoices: invoices,
    );
  }

  Future<void> adjustStock({
    required String stockId,
    required String productId,
    required String warehouseId,
    required String adjustmentType,
    required int quantity,
    required String reason,
    String? auditedBy,
    String? notes,
  }) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.adjustStock(
        stockId: stockId,
        productId: productId,
        warehouseId: warehouseId,
        adjustmentType: adjustmentType,
        quantity: quantity,
        reason: reason,
        auditedBy: auditedBy,
        notes: notes,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await Future.wait([loadStocks(), loadHistory()]);
      }
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> transferStock({
    required String productId,
    required String fromWarehouseId,
    required String toWarehouseId,
    required int quantity,
    String? notes,
  }) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.transferStock(
        productId: productId,
        fromWarehouseId: fromWarehouseId,
        toWarehouseId: toWarehouseId,
        quantity: quantity,
        notes: notes,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await Future.wait([loadStocks(), loadHistory()]);
      }
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<StockRecordModel?> fetchStockDetail({
    required String stockId,
    required String productId,
  }) {
    return _repo.fetchStockDetail(
      stockId: stockId,
      productId: productId,
      accountEmail: _currentAccountEmail(),
      branchId: _currentBranchId(),
    );
  }

  Future<List<StockMovementModel>> fetchStockItemHistory({
    required String stockId,
    required String productId,
    String? warehouseId,
  }) {
    return _repo.fetchStockItemHistory(
      stockId: stockId,
      productId: productId,
      warehouseId: warehouseId,
      accountEmail: _currentAccountEmail(),
      branchId: _currentBranchId(),
    );
  }

  Future<void> recordStockInward({
    required String stockId,
    required String productId,
    required String warehouseId,
    required String purchaseDate,
    required String referenceNumber,
    required String supplierName,
    required String receivedBy,
    required int quantity,
    double? unitRate,
    String? notes,
  }) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.recordStockInward(
        stockId: stockId,
        productId: productId,
        warehouseId: warehouseId,
        purchaseDate: purchaseDate,
        referenceNumber: referenceNumber,
        supplierName: supplierName,
        receivedBy: receivedBy,
        quantity: quantity,
        unitRate: unitRate,
        notes: notes,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await Future.wait([loadStocks(), loadHistory()]);
      }
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setWarehouseFilter(String warehouseFilter) {
    state = state.copyWith(selectedWarehouseFilter: warehouseFilter);
  }

  void setBatchFilter(String batchFilter) {
    state = state.copyWith(selectedBatchFilter: batchFilter);
  }

  void setHistorySearchQuery(String query) {
    state = state.copyWith(historySearchQuery: query);
  }

  void setIntervalDays(int days) {
    state = state.copyWith(selectedIntervalDays: days);
  }

  static String _friendlyError(Object e) {
    if (e is StockApiException) return e.message;
    return e.toString();
  }
}

final stocksStateProvider =
    StateNotifierProvider<StocksStateNotifier, StocksState>((ref) {
  return StocksStateNotifier(
    ref.watch(stocksRepositoryProvider),
    ref,
  );
});

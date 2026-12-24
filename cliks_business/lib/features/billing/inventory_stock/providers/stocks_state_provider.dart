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

/// Optional target stock record set before navigating to [AppRoute.stock]
/// (e.g. from Dashboard "Stock Log" button) so [StockPage] opens its
/// [StockDetailView] immediately.
final pendingStockDetailTargetProvider = StateProvider<StockRecordModel?>(
  (ref) => null,
);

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

  StockProductMeta? productMetaFor(StockRecordModel s) {
    if (s.productId.isNotEmpty && productsById.containsKey(s.productId)) {
      return productsById[s.productId];
    }
    final sSku = s.sku.trim().toLowerCase();
    final sName = s.productName.trim().toLowerCase();
    final sWh = s.warehouseName.trim().toLowerCase();

    StockProductMeta? best;
    for (final m in productsById.values) {
      final mSku = m.sku.trim().toLowerCase();
      final mName = m.name.trim().toLowerCase();
      final skuMatch = sSku.isNotEmpty && mSku == sSku;
      final nameMatch = sName.isNotEmpty && mName == sName;
      if (skuMatch && nameMatch) {
        if (sWh.isNotEmpty && m.warehouseName.trim().toLowerCase() == sWh) {
          return m;
        }
        best ??= m;
      } else if (skuMatch || nameMatch) {
        best ??= m;
      }
    }
    return best;
  }

  double get totalValuation {
    var sum = 0.0;
    for (final s in stocks) {
      final prodCost = productMetaFor(s)?.purchasePrice;
      sum += s.effectiveValuation(prodCost) ?? 0.0;
    }
    return sum;
  }

  int get lowStockAlertsCount {
    var count = 0;
    for (final s in stocks) {
      final meta = productMetaFor(s);
      final isUnlimited = meta?.isUnlimited ?? false;
      if (isUnlimited) continue;
      final minLvl = s.minStockLevel > 0 ? s.minStockLevel : (meta?.minStockLevel ?? 0);
      final dmg = s.damagedQty ?? meta?.damagedStock ?? 0;
      final exp = s.expiredQty ?? meta?.expiredStock ?? 0;
      final avail = s.availableStock ?? (s.quantity - dmg - exp).clamp(0, s.quantity);
      if (minLvl > 0 && avail <= minLvl) count++;
    }
    return count;
  }

  String warehouseNameFor(StockRecordModel s) {
    final sName = s.warehouseName.trim();
    if (sName.isNotEmpty &&
        sName.toLowerCase() != 'warehouse' &&
        int.tryParse(sName) == null) {
      return sName;
    }
    final meta = productMetaFor(s);
    if (meta != null) {
      final mName = meta.warehouseName.trim();
      if (mName.isNotEmpty && int.tryParse(mName) == null) {
        return mName;
      }
    }
    final candidates = [
      s.warehouseId.trim(),
      if (int.tryParse(sName) != null) sName,
      if (meta != null && meta.warehouseId.trim().isNotEmpty) meta.warehouseId.trim(),
    ];
    for (final c in candidates) {
      if (c.isEmpty) continue;
      for (final w in warehouses) {
        if (w.id == c) return w.name;
      }
    }
    if (sName.isNotEmpty) return sName;
    return 'Warehouse';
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
      final whName = warehouseNameFor(s);
      if (selectedWarehouseFilter != 'All Warehouses' &&
          s.warehouseId != selectedWarehouseFilter &&
          s.warehouseName != selectedWarehouseFilter &&
          whName != selectedWarehouseFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        return s.productName.toLowerCase().contains(q) ||
            s.sku.toLowerCase().contains(q) ||
            s.productId.toLowerCase().contains(q) ||
            s.warehouseName.toLowerCase().contains(q) ||
            whName.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  List<StockBatchModel> get effectiveBatches {
    if (batches.isNotEmpty) return batches;
    final derived = <StockBatchModel>[];
    for (final p in productsById.values) {
      if (p.batchNumber.trim().isNotEmpty || p.expiryDate != null) {
        derived.add(
          StockBatchModel(
            id: p.id,
            batchNumber: p.batchNumber.trim().isNotEmpty
                ? p.batchNumber.trim()
                : 'BATCH-${p.id}',
            productId: p.id,
            productName: p.name,
            expiryDate: p.expiryDate,
            quantity: p.quantity,
            warehouseName: p.warehouseName,
          ),
        );
      }
    }
    return derived;
  }

  List<StockBatchModel> get filteredBatches {
    final now = DateTime.now();
    return effectiveBatches.where((b) {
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

    for (final p in productsById.values) {
      if (p.id.isEmpty) continue;
      stockByProduct[p.id] = p.quantity;
      nameByProduct[p.id] = p.name;
      if (p.sku.isNotEmpty) skuByProduct[p.id] = p.sku;
      unitByProduct[p.id] = p.unit;
    }

    for (final s in stocks) {
      final meta = productMetaFor(s);
      final pid = s.productId.isNotEmpty ? s.productId : (meta?.id ?? s.id);
      if (pid.isEmpty) continue;
      if (!productsById.containsKey(pid)) {
        stockByProduct[pid] = (stockByProduct[pid] ?? 0) + s.quantity;
      }
      nameByProduct.putIfAbsent(pid, () => s.productName);
      if (s.sku.isNotEmpty) skuByProduct.putIfAbsent(pid, () => s.sku);
      unitByProduct.putIfAbsent(pid, () => meta?.unit ?? s.unit);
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
      final custName = (inv['client_name'] ??
              inv['customer_name'] ??
              (inv['customer'] is Map ? inv['customer']['name'] : null) ??
              'Walk-in Customer')
          .toString()
          .trim();
      final resolvedCustName = custName.isEmpty ? 'Walk-in Customer' : custName;

      final items = inv['items'];
      if (items is! List) continue;

      for (final rawItem in items.whereType<Map>()) {
        final rawPid = (rawItem['product_id'] ?? rawItem['id'] ?? '').toString();
        final itemName = (rawItem['name'] ?? rawItem['description'] ?? '')
            .toString()
            .trim();
        var pid = rawPid;
        if (pid.isEmpty && itemName.isNotEmpty) {
          for (final m in productsById.values) {
            if (m.name.trim().toLowerCase() == itemName.toLowerCase()) {
              pid = m.id;
              break;
            }
          }
        }
        if (pid.isEmpty) continue;
        if (!nameByProduct.containsKey(pid) && itemName.isNotEmpty) {
          nameByProduct[pid] = itemName;
        }

        final rawQty = rawItem['quantity'] ?? rawItem['qty'] ?? 0;
        final qtyNum = rawQty is num
            ? rawQty.toDouble()
            : (double.tryParse(rawQty.toString()) ?? 0.0);
        final qty = qtyNum.round();

        final rawTotal = rawItem['total'] ?? rawItem['amount'] ?? 0;
        final lineTotal = rawTotal is num
            ? rawTotal.toDouble()
            : (double.tryParse(rawTotal.toString()) ?? 0.0);

        intervalQty[pid] = (intervalQty[pid] ?? 0) + qty;
        intervalAmt[pid] = (intervalAmt[pid] ?? 0.0) + lineTotal;
        if (isToday) {
          dailyQty[pid] = (dailyQty[pid] ?? 0) + qty;
          dailyAmt[pid] = (dailyAmt[pid] ?? 0.0) + lineTotal;
        }

        final prodCustMap =
            customersByProduct.putIfAbsent(pid, () => {});
        final custKey = custId.isNotEmpty ? custId : resolvedCustName;
        final prev = prodCustMap[custKey];
        prodCustMap[custKey] = ProductCustomerSaleModel(
          customerId: custId,
          customerName: resolvedCustName,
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
      final curStock = stockByProduct[pid] ?? 0;
      return ProductDailySalesModel(
        productId: pid,
        productName: name,
        sku: sku,
        sellingPrice: pMeta?.sellingPrice ?? 0.0,
        startingQuantity: curStock,
        currentStock: curStock,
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
          item.sku.toLowerCase().contains(q) ||
          item.customers.any((c) => c.customerName.toLowerCase().contains(q));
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

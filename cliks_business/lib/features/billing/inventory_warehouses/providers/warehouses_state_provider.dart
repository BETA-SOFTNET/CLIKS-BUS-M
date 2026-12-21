import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/providers/subscription_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/warehouse_models.dart';
import '../repositories/warehouse_repository.dart';
import '../services/warehouse_api_service.dart';

final warehouseApiServiceProvider = Provider<WarehouseApiService>((ref) {
  return WarehouseApiService();
});

final warehousesRepositoryProvider = Provider<WarehouseRepository>((ref) {
  return WarehouseRepository(api: ref.watch(warehouseApiServiceProvider));
});

@immutable
class WarehousesState {
  final String accountKey;
  final String currentStaffName;
  final String? branchId;

  final List<WarehouseFacilityModel> warehouses;
  final List<WarehouseStockRowModel> stocks;
  final List<WarehouseTransferModel> transfers;
  final List<GoodsInwardReceiptModel> inwardReceipts;
  final List<PurchaseOrderLookupModel> purchasesLookup;
  final Map<String, WarehouseProductLookupModel> productsById;

  final bool isLoadingWarehouses;
  final bool isLoadingStocks;
  final bool isLoadingInward;
  final bool isSubmitting;

  final String? warehousesError;
  final String? stocksError;
  final String? inwardError;

  final String? selectedWarehouseIdFilter;
  final String? selectedWarehouseNameFilter;
  final String stockSearchQuery;
  final String inwardSearchQuery;

  const WarehousesState({
    this.accountKey = '',
    this.currentStaffName = '',
    this.branchId,
    this.warehouses = const [],
    this.stocks = const [],
    this.transfers = const [],
    this.inwardReceipts = const [],
    this.purchasesLookup = const [],
    this.productsById = const {},
    this.isLoadingWarehouses = false,
    this.isLoadingStocks = false,
    this.isLoadingInward = false,
    this.isSubmitting = false,
    this.warehousesError,
    this.stocksError,
    this.inwardError,
    this.selectedWarehouseIdFilter,
    this.selectedWarehouseNameFilter,
    this.stockSearchQuery = '',
    this.inwardSearchQuery = '',
  });

  int get activeGodownCount => warehouses.where((w) => w.isActive).length;

  double get multiWarehouseWorth {
    var sum = 0.0;
    for (final s in stocks) {
      final prodCost = productsById[s.productId]?.purchasePrice;
      sum += s.effectiveValuation(prodCost) ?? 0.0;
    }
    return sum;
  }

  List<WarehouseTransferModel> get activeShipments =>
      transfers.where((t) => t.isInTransit).toList();

  int get activeShipmentsCount => activeShipments.length;

  int get activeShipmentsQty =>
      activeShipments.fold<int>(0, (s, t) => s + t.quantity);

  int get inwardReceiptsCount => inwardReceipts.length;

  int occupiedUnitsForWarehouse(String warehouseId) {
    return stocks
        .where((s) => s.warehouseId == warehouseId)
        .fold<int>(0, (sum, s) => sum + s.quantity);
  }

  double valuationForWarehouse(String warehouseId) {
    var sum = 0.0;
    for (final s in stocks.where((r) => r.warehouseId == warehouseId)) {
      final prodCost = productsById[s.productId]?.purchasePrice;
      sum += s.effectiveValuation(prodCost) ?? 0.0;
    }
    return sum;
  }

  int inTransitQtyForRow(WarehouseStockRowModel row) {
    if (row.inTransitQty != null) return row.inTransitQty!;
    return activeShipments
        .where(
          (t) =>
              t.productId == row.productId &&
              (t.fromWarehouseId == row.warehouseId ||
                  t.toWarehouseId == row.warehouseId),
        )
        .fold<int>(0, (sum, t) => sum + t.quantity);
  }

  bool hasStockInWarehouse(String warehouseId) =>
      stocks.any((s) => s.warehouseId == warehouseId && s.quantity > 0);

  bool hasActiveTransfersInWarehouse(String warehouseId) => activeShipments.any(
        (t) =>
            t.fromWarehouseId == warehouseId ||
            t.toWarehouseId == warehouseId,
      );

  List<WarehouseStockRowModel> get filteredStocks {
    final q = stockSearchQuery.trim().toLowerCase();
    return stocks.where((s) {
      if (selectedWarehouseIdFilter != null &&
          selectedWarehouseIdFilter!.isNotEmpty &&
          s.warehouseId != selectedWarehouseIdFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      final zone = s.storageZone.isNotEmpty
          ? s.storageZone
          : (productsById[s.productId]?.storageZone ?? '');
      return s.productName.toLowerCase().contains(q) ||
          s.sku.toLowerCase().contains(q) ||
          s.warehouseName.toLowerCase().contains(q) ||
          zone.toLowerCase().contains(q);
    }).toList();
  }

  List<GoodsInwardReceiptModel> get filteredInwardReceipts {
    final q = inwardSearchQuery.trim().toLowerCase();
    return inwardReceipts.where((r) {
      if (selectedWarehouseIdFilter != null &&
          selectedWarehouseIdFilter!.isNotEmpty &&
          r.destinationWarehouseId.isNotEmpty &&
          r.destinationWarehouseId != selectedWarehouseIdFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return r.inwardCode.toLowerCase().contains(q) ||
          r.purchaseBillRef.toLowerCase().contains(q) ||
          r.productDescription.toLowerCase().contains(q) ||
          r.receivedBy.toLowerCase().contains(q) ||
          r.destinationWarehouseName.toLowerCase().contains(q);
    }).toList();
  }

  WarehousesState copyWith({
    String? accountKey,
    String? currentStaffName,
    String? branchId,
    bool clearBranchId = false,
    List<WarehouseFacilityModel>? warehouses,
    List<WarehouseStockRowModel>? stocks,
    List<WarehouseTransferModel>? transfers,
    List<GoodsInwardReceiptModel>? inwardReceipts,
    List<PurchaseOrderLookupModel>? purchasesLookup,
    Map<String, WarehouseProductLookupModel>? productsById,
    bool? isLoadingWarehouses,
    bool? isLoadingStocks,
    bool? isLoadingInward,
    bool? isSubmitting,
    String? warehousesError,
    bool clearWarehousesError = false,
    String? stocksError,
    bool clearStocksError = false,
    String? inwardError,
    bool clearInwardError = false,
    String? selectedWarehouseIdFilter,
    String? selectedWarehouseNameFilter,
    bool clearWarehouseFilter = false,
    String? stockSearchQuery,
    String? inwardSearchQuery,
  }) {
    return WarehousesState(
      accountKey: accountKey ?? this.accountKey,
      currentStaffName: currentStaffName ?? this.currentStaffName,
      branchId: clearBranchId ? null : (branchId ?? this.branchId),
      warehouses: warehouses ?? this.warehouses,
      stocks: stocks ?? this.stocks,
      transfers: transfers ?? this.transfers,
      inwardReceipts: inwardReceipts ?? this.inwardReceipts,
      purchasesLookup: purchasesLookup ?? this.purchasesLookup,
      productsById: productsById ?? this.productsById,
      isLoadingWarehouses: isLoadingWarehouses ?? this.isLoadingWarehouses,
      isLoadingStocks: isLoadingStocks ?? this.isLoadingStocks,
      isLoadingInward: isLoadingInward ?? this.isLoadingInward,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      warehousesError: clearWarehousesError
          ? null
          : (warehousesError ?? this.warehousesError),
      stocksError:
          clearStocksError ? null : (stocksError ?? this.stocksError),
      inwardError:
          clearInwardError ? null : (inwardError ?? this.inwardError),
      selectedWarehouseIdFilter: clearWarehouseFilter
          ? null
          : (selectedWarehouseIdFilter ?? this.selectedWarehouseIdFilter),
      selectedWarehouseNameFilter: clearWarehouseFilter
          ? null
          : (selectedWarehouseNameFilter ?? this.selectedWarehouseNameFilter),
      stockSearchQuery: stockSearchQuery ?? this.stockSearchQuery,
      inwardSearchQuery: inwardSearchQuery ?? this.inwardSearchQuery,
    );
  }
}

class WarehousesStateNotifier extends StateNotifier<WarehousesState> {
  final WarehouseRepository _repo;
  final Ref _ref;
  int _generation = 0;

  WarehousesStateNotifier(this._repo, this._ref)
      : super(const WarehousesState()) {
    _listenToAccountAndBranch();
    _initAndLoad();
  }

  String _currentAccountEmail() =>
      _ref.read(activeAccountProvider).email.trim();

  String _currentStaffName() {
    final acc = _ref.read(activeAccountProvider);
    return acc.name.trim().isNotEmpty ? acc.name.trim() : acc.email.trim();
  }

  String? _currentBranchId() => WarehouseApiService.sanitizeBranchId(
        _ref.read(selectedShowroomScopeProvider),
      );

  void _listenToAccountAndBranch() {
    _ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
      if (prev?.email.trim() != next.email.trim() || prev?.id != next.id) {
        _resetAndReload();
      }
    });

    _ref.listen<String?>(selectedShowroomScopeProvider, (prev, next) {
      if (WarehouseApiService.sanitizeBranchId(prev) !=
          WarehouseApiService.sanitizeBranchId(next)) {
        _resetAndReload();
      }
    });
  }

  void _initAndLoad() {
    final email = _currentAccountEmail();
    final staff = _currentStaffName();
    final branch = _currentBranchId();
    state = state.copyWith(
      accountKey: email,
      currentStaffName: staff,
      branchId: branch,
      clearBranchId: branch == null,
    );
    Future.microtask(refreshAll);
  }

  void _resetAndReload() {
    _generation++;
    state = WarehousesState(
      accountKey: _currentAccountEmail(),
      currentStaffName: _currentStaffName(),
      branchId: _currentBranchId(),
    );
    refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadWarehouses(),
      loadStocksAndTransfers(),
      loadInwardReceipts(),
      loadSupportingLookups(),
    ]);
  }

  Future<void> loadWarehouses() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    if (!mounted) return;
    state = state.copyWith(isLoadingWarehouses: true, clearWarehousesError: true);

    try {
      final list = await _repo.fetchWarehouses(
        accountEmail: email,
        branchId: branch,
      );
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        warehouses: list,
        isLoadingWarehouses: false,
        clearWarehousesError: true,
      );
    } catch (e) {
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        isLoadingWarehouses: false,
        warehousesError: _friendlyError(e),
      );
    }
  }

  Future<void> loadStocksAndTransfers() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    if (!mounted) return;
    state = state.copyWith(isLoadingStocks: true, clearStocksError: true);

    try {
      final results = await Future.wait([
        _repo.fetchWarehouseStock(accountEmail: email, branchId: branch),
        _repo.fetchWarehouseTransfers(accountEmail: email, branchId: branch),
      ]);
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        stocks: results[0] as List<WarehouseStockRowModel>,
        transfers: results[1] as List<WarehouseTransferModel>,
        isLoadingStocks: false,
        clearStocksError: true,
      );
    } catch (e) {
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        isLoadingStocks: false,
        stocksError: _friendlyError(e),
      );
    }
  }

  Future<void> loadInwardReceipts() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    if (!mounted) return;
    state = state.copyWith(isLoadingInward: true, clearInwardError: true);

    try {
      final logs = await _repo.fetchGoodsInwardLogs(
        accountEmail: email,
        branchId: branch,
      );
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        inwardReceipts: logs,
        isLoadingInward: false,
        clearInwardError: true,
      );
    } catch (e) {
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        isLoadingInward: false,
        inwardError: _friendlyError(e),
      );
    }
  }

  Future<void> loadSupportingLookups() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    final results = await Future.wait([
      _repo.fetchPurchasesLookup(accountEmail: email, branchId: branch),
      _repo.fetchProductsLookup(accountEmail: email, branchId: branch),
    ]);
    if (!mounted || gen != _generation) return;
    state = state.copyWith(
      purchasesLookup: results[0] as List<PurchaseOrderLookupModel>,
      productsById: results[1] as Map<String, WarehouseProductLookupModel>,
    );
  }

  Future<WarehouseFacilityModel> createWarehouse({
    required String name,
    required String code,
    required String location,
    required int capacity,
    bool isActive = true,
    String? facilityType,
    String? address,
    String? pincode,
    String? city,
    String? stateName,
    String? contactPerson,
    String? phone,
    String? email,
  }) async {
    final account = _ref.read(currentSubscriptionScopeProvider).$1;
    final accEmail = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await _ref.read(subscriptionAccessProvider).create(
        BusinessQuota.warehouses,
        (_) async => (await _repo.fetchWarehouses(
          accountEmail: account,
          branchId: allShowroomsForSubscriptionUsage,
        )).length,
        () => _repo.createWarehouse(
        name: name,
        code: code,
        location: location,
        capacity: capacity,
        isActive: isActive,
        facilityType: facilityType,
        address: address,
        pincode: pincode,
        city: city,
        state: stateName,
        contactPerson: contactPerson,
        phone: phone,
        email: email,
        accountEmail: accEmail,
        branchId: branch,
      ),
      );
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await loadWarehouses();
      }
      return created;
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<WarehouseFacilityModel> updateWarehouse({
    required String warehouseId,
    required String name,
    required String code,
    required String location,
    required int capacity,
    required bool isActive,
    String? facilityType,
    String? address,
    String? pincode,
    String? city,
    String? stateName,
    String? contactPerson,
    String? phone,
    String? email,
  }) async {
    final accEmail = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      final updated = await _repo.updateWarehouse(
        warehouseId: warehouseId,
        name: name,
        code: code,
        location: location,
        capacity: capacity,
        isActive: isActive,
        facilityType: facilityType,
        address: address,
        pincode: pincode,
        city: city,
        state: stateName,
        contactPerson: contactPerson,
        phone: phone,
        email: email,
        accountEmail: accEmail,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await Future.wait([loadWarehouses(), loadStocksAndTransfers()]);
      }
      return updated;
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deleteWarehouse(WarehouseFacilityModel wh) async {
    final accEmail = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.deleteWarehouse(
        warehouseId: wh.id,
        accountEmail: accEmail,
        branchId: branch,
      );
      if (mounted) {
        final clearFilter = state.selectedWarehouseIdFilter == wh.id;
        state = state.copyWith(
          isSubmitting: false,
          clearWarehouseFilter: clearFilter,
        );
        await Future.wait([
          loadWarehouses(),
          loadStocksAndTransfers(),
          loadInwardReceipts(),
        ]);
      }
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> logGoodsInwardReceipt({
    String? purchaseId,
    required String purchaseBillRef,
    required String productId,
    required String warehouseId,
    required int quantity,
    required String receivedBy,
    String? notes,
  }) async {
    final accEmail = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.logGoodsInwardReceipt(
        purchaseId: purchaseId,
        purchaseBillRef: purchaseBillRef,
        productId: productId,
        warehouseId: warehouseId,
        quantity: quantity,
        receivedBy: receivedBy,
        notes: notes,
        accountEmail: accEmail,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await Future.wait([
          loadWarehouses(),
          loadStocksAndTransfers(),
          loadInwardReceipts(),
          loadSupportingLookups(),
        ]);
      }
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<List<WarehouseStockRowModel>> fetchProductsForWarehouse(
    WarehouseFacilityModel warehouse,
  ) async {
    final rows = await _repo.fetchProductsForWarehouse(
      warehouseId: warehouse.id,
      warehouseName: warehouse.name,
      accountEmail: _currentAccountEmail(),
      branchId: _currentBranchId(),
    );
    final byProductId = <String, WarehouseStockRowModel>{};
    for (final r in rows) {
      final key = r.productId.isNotEmpty ? r.productId : r.id;
      byProductId[key] = r;
    }
    // Also merge any stock rows or catalog products explicitly assigned to this warehouse
    for (final s in state.stocks.where(
      (s) =>
          s.warehouseId == warehouse.id ||
          (s.warehouseId.isEmpty &&
              s.warehouseName.toLowerCase() == warehouse.name.toLowerCase()),
    )) {
      final key = s.productId.isNotEmpty ? s.productId : s.id;
      byProductId.putIfAbsent(key, () => s);
    }
    for (final p in state.productsById.values.where(
      (p) =>
          p.warehouseId == warehouse.id ||
          (p.warehouseId.isEmpty &&
              p.warehouseName.toLowerCase() == warehouse.name.toLowerCase()),
    )) {
      byProductId.putIfAbsent(
        p.id,
        () => WarehouseStockRowModel(
          id: p.id,
          productId: p.id,
          productName: p.name,
          sku: p.sku,
          warehouseId: warehouse.id,
          warehouseName: warehouse.name,
          storageZone: p.storageZone,
          categoryName: p.categoryName,
          quantity: p.stockQuantity,
          minStockLevel: p.minStockLevel,
          avgCost: p.purchasePrice > 0 ? p.purchasePrice : null,
          unit: p.unit,
        ),
      );
    }
    return byProductId.values.toList();
  }

  void setWarehouseFilter(WarehouseFacilityModel? warehouse) {
    if (warehouse == null) {
      state = state.copyWith(clearWarehouseFilter: true);
    } else {
      state = state.copyWith(
        selectedWarehouseIdFilter: warehouse.id,
        selectedWarehouseNameFilter: warehouse.name,
      );
    }
  }

  void clearWarehouseFilter() {
    state = state.copyWith(clearWarehouseFilter: true);
  }

  void setStockSearchQuery(String query) {
    state = state.copyWith(stockSearchQuery: query);
  }

  void setInwardSearchQuery(String query) {
    state = state.copyWith(inwardSearchQuery: query);
  }

  static String _friendlyError(Object e) {
    if (e is WarehouseApiException) return e.message;
    return e.toString();
  }
}

final warehousesStateProvider =
    StateNotifierProvider<WarehousesStateNotifier, WarehousesState>((ref) {
  return WarehousesStateNotifier(
    ref.watch(warehousesRepositoryProvider),
    ref,
  );
});

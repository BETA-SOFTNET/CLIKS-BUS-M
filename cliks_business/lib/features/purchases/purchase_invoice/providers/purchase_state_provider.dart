import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/providers/subscription_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/purchase_models.dart';
import '../repositories/purchase_repository.dart';
import '../services/purchase_api_service.dart';

enum PurchaseLoadStatus { initial, loading, loaded, error }

class PurchaseResourceState<T> {
  final T data;
  final PurchaseLoadStatus status;
  final String? error;
  final DateTime? lastFetchedAt;

  const PurchaseResourceState({
    required this.data,
    this.status = PurchaseLoadStatus.initial,
    this.error,
    this.lastFetchedAt,
  });

  bool get isLoading => status == PurchaseLoadStatus.loading;
  bool get isLoaded => status == PurchaseLoadStatus.loaded;

  bool isStale([Duration maxAge = const Duration(minutes: 2)]) {
    if (lastFetchedAt == null) return true;
    return DateTime.now().difference(lastFetchedAt!) > maxAge;
  }

  PurchaseResourceState<T> copyWith({
    T? data,
    PurchaseLoadStatus? status,
    String? error,
    bool clearError = false,
    DateTime? lastFetchedAt,
  }) {
    return PurchaseResourceState<T>(
      data: data ?? this.data,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
    );
  }
}

class PurchaseState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isSubmitting;
  final PurchaseResourceState<List<PurchaseOrderModel>> purchases;
  final PurchaseResourceState<List<PurchaseReturnModel>> returns;
  final PurchaseResourceState<List<PurchaseSupplierModel>> suppliers;
  final PurchaseResourceState<List<PurchaseSupplierModel>> networkSuppliers;
  final PurchaseResourceState<List<PurchaseProductModel>> products;
  final PurchaseResourceState<List<PurchaseStockItemModel>> stock;
  final PurchaseResourceState<List<PurchaseWarehouseModel>> warehouses;
  final PurchaseResourceState<PurchaseSettingsModel> settings;
  final PurchaseResourceState<List<PurchaseChatMessageModel>> supplierChats;

  const PurchaseState({
    this.accountKey = '',
    this.branchScope = '',
    this.generation = 0,
    this.isSubmitting = false,
    this.purchases = const PurchaseResourceState(data: []),
    this.returns = const PurchaseResourceState(data: []),
    this.suppliers = const PurchaseResourceState(data: []),
    this.networkSuppliers = const PurchaseResourceState(data: []),
    this.products = const PurchaseResourceState(data: []),
    this.stock = const PurchaseResourceState(data: []),
    this.warehouses = const PurchaseResourceState(data: []),
    this.settings = const PurchaseResourceState(data: PurchaseSettingsModel()),
    this.supplierChats = const PurchaseResourceState(data: []),
  });

  factory PurchaseState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return PurchaseState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
    );
  }

  List<PurchaseOrderModel> get _activePurchases =>
      purchases.data.where((p) => !p.isCancelled).toList();

  List<PurchaseOrderModel> get purchaseOrders =>
      purchases.data.where((p) => !p.isIncoming).toList();

  List<PurchaseOrderModel> get incomingOrders =>
      purchases.data.where((p) => p.isIncoming).toList();

  List<PurchaseOrderModel> get purchaseBills =>
      purchases.data.where((p) => !p.isIncoming && p.isBillRecord).toList();

  double get outwardProcurement => _activePurchases
      .where((p) => !p.isIncoming)
      .fold<double>(0.0, (s, p) => s + p.grandTotal);

  int get activePoCycles => purchaseOrders
      .where((p) => !p.isCancelled && !p.isCompleted)
      .length;

  /// Actual GST Input Tax Credit sum from fetched purchases (never derived from total).
  double get claimableItc => _activePurchases
      .where((p) => !p.isIncoming)
      .fold<double>(0.0, (s, p) => s + p.gstTotal);

  double get refundAdjustments =>
      returns.data.fold<double>(0.0, (s, r) => s + r.refundAmount);

  PurchaseState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isSubmitting,
    PurchaseResourceState<List<PurchaseOrderModel>>? purchases,
    PurchaseResourceState<List<PurchaseReturnModel>>? returns,
    PurchaseResourceState<List<PurchaseSupplierModel>>? suppliers,
    PurchaseResourceState<List<PurchaseSupplierModel>>? networkSuppliers,
    PurchaseResourceState<List<PurchaseProductModel>>? products,
    PurchaseResourceState<List<PurchaseStockItemModel>>? stock,
    PurchaseResourceState<List<PurchaseWarehouseModel>>? warehouses,
    PurchaseResourceState<PurchaseSettingsModel>? settings,
    PurchaseResourceState<List<PurchaseChatMessageModel>>? supplierChats,
  }) {
    return PurchaseState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      purchases: purchases ?? this.purchases,
      returns: returns ?? this.returns,
      suppliers: suppliers ?? this.suppliers,
      networkSuppliers: networkSuppliers ?? this.networkSuppliers,
      products: products ?? this.products,
      stock: stock ?? this.stock,
      warehouses: warehouses ?? this.warehouses,
      settings: settings ?? this.settings,
      supplierChats: supplierChats ?? this.supplierChats,
    );
  }
}

final purchaseApiServiceProvider = Provider<PurchaseApiService>(
  (ref) => PurchaseApiService(),
);

final purchaseRepositoryProvider = Provider<PurchaseRepository>(
  (ref) => PurchaseRepository(apiService: ref.watch(purchaseApiServiceProvider)),
);

class PurchaseStateNotifier extends StateNotifier<PurchaseState> {
  final PurchaseRepository _repo;
  bool _initialized = false;

  final SubscriptionAccess? _subscriptionAccess;

  PurchaseStateNotifier(this._repo, [this._subscriptionAccess]) : super(const PurchaseState());

  String? get _effectiveAccountEmail =>
      state.accountKey.trim().isNotEmpty ? state.accountKey.trim() : null;

  String? get _effectiveBranchId {
    final b = state.branchScope.trim();
    if (b.isEmpty || b.toLowerCase().startsWith('all ')) return null;
    return b;
  }

  void syncContext({
    required String accountKey,
    required String branchScope,
  }) {
    final normAcct = accountKey.trim().toLowerCase();
    final normBranch = branchScope.trim();
    if (normAcct == state.accountKey && normBranch == state.branchScope) return;
    state = PurchaseState.fresh(
      accountKey: normAcct,
      branchScope: normBranch,
      generation: state.generation + 1,
    );
    _initialized = false;
    if (normAcct.isNotEmpty) {
      initializeIfNeeded();
    }
  }

  Future<void> initializeIfNeeded() async {
    if (state.accountKey.trim().isEmpty) return;
    if (_initialized) return;
    _initialized = true;
    await refreshAll();
  }

  Future<void> refreshAll() async {
    if (state.accountKey.trim().isEmpty) return;
    await Future.wait([
      fetchPurchases(force: true),
      fetchReturns(force: true),
      fetchSettings(force: false),
    ]);
  }

  Future<void> ensureFormDependencies() async {
    await Future.wait([
      fetchSuppliers(force: false),
      fetchNetworkSuppliers(force: false),
      fetchProducts(force: false),
      fetchWarehouses(force: false),
      fetchStock(force: false),
    ]);
  }

  Future<void> fetchPurchases({bool force = false}) async {
    if (!force && state.purchases.isLoading) return;
    if (!force && state.purchases.isLoaded && !state.purchases.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      purchases: state.purchases.copyWith(status: PurchaseLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getPurchases(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        purchases: PurchaseResourceState(
          data: result,
          status: PurchaseLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is PurchaseApiException ? e.message : e.toString();
      state = state.copyWith(
        purchases: state.purchases.copyWith(status: PurchaseLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchReturns({bool force = false}) async {
    if (state.returns.isLoading) return;
    if (!force && state.returns.isLoaded && !state.returns.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      returns: state.returns.copyWith(status: PurchaseLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getReturns(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        returns: PurchaseResourceState(
          data: result,
          status: PurchaseLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      if (e is PurchaseApiException && e.statusCode == 404) {
        state = state.copyWith(
          returns: PurchaseResourceState(
            data: const [],
            status: PurchaseLoadStatus.loaded,
            lastFetchedAt: DateTime.now(),
          ),
        );
        return;
      }
      final msg = e is PurchaseApiException ? e.message : e.toString();
      state = state.copyWith(
        returns: state.returns.copyWith(status: PurchaseLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchSuppliers({bool force = false}) async {
    if (state.suppliers.isLoading) return;
    if (!force && state.suppliers.isLoaded && !state.suppliers.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      suppliers: state.suppliers.copyWith(status: PurchaseLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getSuppliers(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        suppliers: PurchaseResourceState(
          data: result,
          status: PurchaseLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is PurchaseApiException ? e.message : e.toString();
      state = state.copyWith(
        suppliers: state.suppliers.copyWith(status: PurchaseLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchNetworkSuppliers({bool force = false}) async {
    if (state.networkSuppliers.isLoading) return;
    if (!force && state.networkSuppliers.isLoaded && !state.networkSuppliers.isStale()) return;
    final gen = state.generation;
    try {
      final result = await _repo.getNetworkSuppliers(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        networkSuppliers: PurchaseResourceState(
          data: result,
          status: PurchaseLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (_) {}
  }

  Future<void> fetchProducts({bool force = false}) async {
    if (state.products.isLoading) return;
    if (!force && state.products.isLoaded && !state.products.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      products: state.products.copyWith(status: PurchaseLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getProducts(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        products: PurchaseResourceState(
          data: result,
          status: PurchaseLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is PurchaseApiException ? e.message : e.toString();
      state = state.copyWith(
        products: state.products.copyWith(status: PurchaseLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchWarehouses({bool force = false}) async {
    if (state.warehouses.isLoading) return;
    if (!force && state.warehouses.isLoaded && !state.warehouses.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      warehouses: state.warehouses.copyWith(status: PurchaseLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getWarehouses(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        warehouses: PurchaseResourceState(
          data: result,
          status: PurchaseLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is PurchaseApiException ? e.message : e.toString();
      state = state.copyWith(
        warehouses: state.warehouses.copyWith(status: PurchaseLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> fetchStock({bool force = false}) async {
    if (state.stock.isLoading) return;
    if (!force && state.stock.isLoaded && !state.stock.isStale()) return;
    final gen = state.generation;
    try {
      final result = await _repo.getStock(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        stock: PurchaseResourceState(
          data: result,
          status: PurchaseLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (_) {}
  }

  Future<void> fetchSettings({bool force = false}) async {
    if (state.settings.isLoading) return;
    if (!force && state.settings.isLoaded && !state.settings.isStale()) return;
    final gen = state.generation;
    try {
      final result = await _repo.getSettings(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        settings: PurchaseResourceState(
          data: result,
          status: PurchaseLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (_) {}
  }

  Future<void> fetchSupplierChats(String supplierId) async {
    if (supplierId.trim().isEmpty) return;
    final gen = state.generation;
    state = state.copyWith(
      supplierChats:
          state.supplierChats.copyWith(status: PurchaseLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getSupplierChats(
        supplierId: supplierId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        supplierChats: PurchaseResourceState(
          data: result,
          status: PurchaseLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is PurchaseApiException ? e.message : e.toString();
      state = state.copyWith(
        supplierChats: state.supplierChats.copyWith(status: PurchaseLoadStatus.error, error: msg),
      );
    }
  }

  // ── Mutations ──

  Future<int> _purchaseBillCount(SubscriptionLimits limits, String? account) async {
    final rows = await _repo.getPurchases(
          accountEmail: account,
          branchId: allShowroomsForSubscriptionUsage,
        );
    return limits.annualCount(
      rows.where((row) => row.isBillRecord && !row.isIncoming)
          .map((row) => row.createdAt ?? DateTime.tryParse(row.purchaseDate)),
      DateTime.now(),
    );
  }

  Future<void> checkPurchaseBillQuota() async {
    final account = _effectiveAccountEmail;
    await _subscriptionAccess?.checkQuota(
      BusinessQuota.purchaseBills,
      count: (limits) => _purchaseBillCount(limits, account),
    );
  }

  Future<PurchaseOrderModel> createPurchase(Map<String, dynamic> payload) async {
    if (state.isSubmitting) {
      throw const PurchaseApiException(statusCode: 409, message: 'Submission already in progress.');
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final account = _effectiveAccountEmail;
      final branch = _effectiveBranchId;
      final access = _subscriptionAccess;
      final type = payload['order_type']?.toString().toUpperCase();
      Future<PurchaseOrderModel> submit() => _repo.createPurchase(
        payload: payload,
        accountEmail: account,
        branchId: branch,
      );
      final PurchaseOrderModel created;
      if (access == null) {
        created = await submit();
      } else if (type == 'BILL' || type == 'INVOICE') {
        created = await access.create(
          BusinessQuota.purchaseBills,
          (limits) => _purchaseBillCount(limits, account),
          submit,
        );
      } else {
        await access.requireTier(
          type == 'INTERNAL_REQUISITION' ? BusinessTier.standard : BusinessTier.micro,
          type == 'INTERNAL_REQUISITION' ? 'Stock requests' : 'Purchase orders',
        );
        created = await submit();
      }
      if (!mounted) return created;
      state = state.copyWith(isSubmitting: false);
      await fetchPurchases(force: true);
      return created;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<PurchaseOrderModel> updatePurchase({
    required String purchaseId,
    required Map<String, dynamic> payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final updated = await _repo.updatePurchase(
        purchaseId: purchaseId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return updated;
      state = state.copyWith(isSubmitting: false);
      await fetchPurchases(force: true);
      return updated;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deletePurchase(String purchaseId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.deletePurchase(
        purchaseId: purchaseId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchPurchases(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> recordPayment({
    required String purchaseId,
    required Map<String, dynamic> payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.recordPayment(
        purchaseId: purchaseId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchPurchases(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> receiveGoods({
    required String purchaseId,
    required Map<String, dynamic> payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.receiveGoods(
        purchaseId: purchaseId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([fetchPurchases(force: true), fetchStock(force: true)]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> updateStockFromPurchase({
    required String purchaseId,
    required Map<String, dynamic> payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.updateStockFromPurchase(
        purchaseId: purchaseId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([fetchPurchases(force: true), fetchStock(force: true)]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> fulfillInternalRequisition({
    required String purchaseId,
    required Map<String, dynamic> payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.fulfillInternalRequisition(
        purchaseId: purchaseId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([fetchPurchases(force: true), fetchStock(force: true)]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> supplierConfirm({
    required String purchaseId,
    Map<String, dynamic>? payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.supplierConfirm(
        purchaseId: purchaseId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      final confirmed = payload?['confirmed'] != false;
      final nextStatus = (payload?['status'] ?? (confirmed ? 'Confirmed by You' : 'Rejected')).toString();
      final updatedList = state.purchases.data.map((p) {
        if (p.id != purchaseId) return p;
        return PurchaseOrderModel(
          id: p.id,
          purchaseNumber: p.purchaseNumber,
          purchaseDate: p.purchaseDate,
          dueDate: p.dueDate,
          supplierId: p.supplierId,
          supplierName: p.supplierName,
          supplierGstin: p.supplierGstin,
          supplierEmail: p.supplierEmail,
          supplierPhone: p.supplierPhone,
          warehouseId: p.warehouseId,
          warehouseName: p.warehouseName,
          items: p.items,
          subtotal: p.subtotal,
          discountTotal: p.discountTotal,
          gstTotal: p.gstTotal,
          cgst: p.cgst,
          sgst: p.sgst,
          igst: p.igst,
          grandTotal: p.grandTotal,
          paidAmount: p.paidAmount,
          paymentMode: p.paymentMode,
          paymentStatus: p.paymentStatus,
          status: nextStatus,
          orderType: p.orderType,
          isIncoming: true,
          supplierConfirmed: confirmed,
          buyerName: p.buyerName,
          buyerEmail: p.buyerEmail,
          advanceAmount: p.advanceAmount,
          orderedQty: p.orderedQty,
          receivedQty: p.receivedQty,
          notes: p.notes,
        );
      }).toList();
      state = state.copyWith(
        isSubmitting: false,
        purchases: state.purchases.copyWith(data: updatedList),
      );
      await fetchPurchases(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> buyerResponse({
    required String purchaseId,
    required String action,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.buyerResponse(
        purchaseId: purchaseId,
        action: action,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchPurchases(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> sendWhatsapp({
    required String purchaseId,
    Map<String, dynamic>? payload,
  }) async {
    await _repo.sendWhatsapp(
      purchaseId: purchaseId,
      payload: payload,
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
  }

  Future<void> importPurchases(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _subscriptionAccess?.requireTier(BusinessTier.micro, 'Bulk CSV import');
      await _repo.importPurchases(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchPurchases(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<String> exportPurchases() async {
    return _repo.exportPurchases(
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
  }

  Future<void> sendSupplierChat({
    required String supplierId,
    required String message,
  }) async {
    await _repo.sendSupplierChat(
      supplierId: supplierId,
      payload: {'message': message},
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
    await fetchSupplierChats(supplierId);
  }
}

final purchaseStateProvider =
    StateNotifierProvider<PurchaseStateNotifier, PurchaseState>((ref) {
  final repo = ref.watch(purchaseRepositoryProvider);
  final notifier = PurchaseStateNotifier(repo, ref.read(subscriptionAccessProvider));

  void syncNow() {
    final activeAcc = ref.read(activeAccountProvider);
    final branchScope = ref.read(selectedShowroomScopeProvider);
    final accountKey = activeAcc.email.isNotEmpty ? activeAcc.email : activeAcc.id;
    notifier.syncContext(accountKey: accountKey, branchScope: branchScope);
  }

  syncNow();
  ref.listen<AccountModel>(activeAccountProvider, (_, _) => syncNow());
  ref.listen<String>(selectedShowroomScopeProvider, (_, _) => syncNow());

  return notifier;
});

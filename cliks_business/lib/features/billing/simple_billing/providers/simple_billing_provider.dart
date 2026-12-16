import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/simple_billing_models.dart';
import '../repositories/simple_billing_repository.dart';
import '../services/simple_billing_api_service.dart';

class SimpleBillingState {
  final String accountKey;
  final String branchScope;
  final int generation;

  final bool isLoadingCatalog;
  final String? catalogError;
  final List<SimpleBillingProductModel> products;
  final int totalProductsCount;

  final bool isLoadingCustomers;
  final List<SimpleBillingCustomerModel> customers;
  final SimpleBillingCustomerModel? selectedCustomer;

  final List<SimpleBillingCartItemModel> cart;
  final List<SimpleBillingHeldCartModel> heldCarts;
  final String paymentMode; // 'Cash', 'UPI', 'Card', 'Pay Later'

  final bool isLoadingRecords;
  final String? recordsError;
  final List<SimpleBillingRecordModel> records;

  final bool isSubmitting;
  final String? activeBillNo;

  const SimpleBillingState({
    required this.accountKey,
    required this.branchScope,
    required this.generation,
    this.isLoadingCatalog = false,
    this.catalogError,
    this.products = const [],
    this.totalProductsCount = 0,
    this.isLoadingCustomers = false,
    this.customers = const [],
    this.selectedCustomer,
    this.cart = const [],
    this.heldCarts = const [],
    this.paymentMode = 'Cash',
    this.isLoadingRecords = false,
    this.recordsError,
    this.records = const [],
    this.isSubmitting = false,
    this.activeBillNo,
  });

  factory SimpleBillingState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) =>
      SimpleBillingState(
        accountKey: accountKey,
        branchScope: branchScope,
        generation: generation,
      );

  int get totalItemsQty => cart.fold<int>(0, (s, i) => s + i.qty);
  double get subtotal => cart.fold<double>(0.0, (s, i) => s + i.lineSubtotal);
  double get taxTotal => cart.fold<double>(0.0, (s, i) => s + i.lineGst);
  double get grandTotal => subtotal + taxTotal;

  SimpleBillingSummaryModel get summary {
    final totalBills = records.length;
    final totalSold = records.fold<int>(0, (s, r) => s + r.totalQty);
    final totalRev = records.fold<double>(0.0, (s, r) => s + r.grandTotal);
    return SimpleBillingSummaryModel(
      totalBills: totalBills,
      totalItemsSold: totalSold,
      totalBillingRevenue: totalRev,
    );
  }

  /// Derives popular products from real records frequency, falling back to
  /// distinct catalogue items without duplicates.
  List<SimpleBillingProductModel> get popularProducts {
    final seenIds = <String>{};
    final result = <SimpleBillingProductModel>[];

    final counts = <String, int>{};
    for (final rec in records) {
      for (final item in rec.items) {
        final pid = item.productId;
        if (pid != null && pid.isNotEmpty) {
          counts[pid] = (counts[pid] ?? 0) + item.qty;
        }
      }
    }

    final sortedIds = counts.keys.toList()
      ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));

    for (final pid in sortedIds) {
      final prod = products.where((p) => p.id == pid).firstOrNull;
      if (prod != null && seenIds.add(prod.id)) {
        result.add(prod);
        if (result.length >= 6) return result;
      }
    }

    for (final prod in products) {
      if (seenIds.add(prod.id)) {
        result.add(prod);
        if (result.length >= 6) break;
      }
    }
    return result;
  }

  SimpleBillingState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isLoadingCatalog,
    String? catalogError,
    bool clearCatalogError = false,
    List<SimpleBillingProductModel>? products,
    int? totalProductsCount,
    bool? isLoadingCustomers,
    List<SimpleBillingCustomerModel>? customers,
    SimpleBillingCustomerModel? selectedCustomer,
    bool clearSelectedCustomer = false,
    List<SimpleBillingCartItemModel>? cart,
    List<SimpleBillingHeldCartModel>? heldCarts,
    String? paymentMode,
    bool? isLoadingRecords,
    String? recordsError,
    bool clearRecordsError = false,
    List<SimpleBillingRecordModel>? records,
    bool? isSubmitting,
    String? activeBillNo,
    bool clearActiveBillNo = false,
  }) {
    return SimpleBillingState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isLoadingCatalog: isLoadingCatalog ?? this.isLoadingCatalog,
      catalogError: clearCatalogError ? null : (catalogError ?? this.catalogError),
      products: products ?? this.products,
      totalProductsCount: totalProductsCount ?? this.totalProductsCount,
      isLoadingCustomers: isLoadingCustomers ?? this.isLoadingCustomers,
      customers: customers ?? this.customers,
      selectedCustomer: clearSelectedCustomer
          ? null
          : (selectedCustomer ?? this.selectedCustomer),
      cart: cart ?? this.cart,
      heldCarts: heldCarts ?? this.heldCarts,
      paymentMode: paymentMode ?? this.paymentMode,
      isLoadingRecords: isLoadingRecords ?? this.isLoadingRecords,
      recordsError: clearRecordsError ? null : (recordsError ?? this.recordsError),
      records: records ?? this.records,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      activeBillNo: clearActiveBillNo ? null : (activeBillNo ?? this.activeBillNo),
    );
  }
}

final simpleBillingRepositoryProvider = Provider<SimpleBillingRepository>((ref) {
  return SimpleBillingRepository();
});

class SimpleBillingNotifier extends StateNotifier<SimpleBillingState> {
  final SimpleBillingRepository _repo;
  bool _initialized = false;
  Timer? _searchDebounce;
  Timer? _sessionDebounce;

  SimpleBillingNotifier({
    required SimpleBillingRepository repository,
    required String accountKey,
    required String branchScope,
  })  : _repo = repository,
        super(
          SimpleBillingState.fresh(
            accountKey: accountKey,
            branchScope: branchScope,
            generation: 0,
          ),
        );

  String? get _activeBranchId {
    final b = state.branchScope.trim();
    return SimpleBillingApiService.sanitizeBranchId(b);
  }

  String? get _activeAccountEmail {
    final a = state.accountKey.trim();
    return a.isEmpty || a.toLowerCase() == 'loading' ? null : a;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _sessionDebounce?.cancel();
    super.dispose();
  }

  void updateContext({
    required String accountKey,
    required String branchScope,
  }) {
    final normAcc = accountKey.trim().toLowerCase();
    final normBranch = branchScope.trim();
    if (normAcc == state.accountKey.trim().toLowerCase() &&
        normBranch == state.branchScope.trim()) {
      return;
    }
    _searchDebounce?.cancel();
    _sessionDebounce?.cancel();
    _initialized = true;
    state = SimpleBillingState.fresh(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: state.generation + 1,
    );
    unawaited(refreshAll());
  }

  Future<void> initializeIfNeeded() async {
    if (_initialized) return;
    _initialized = true;
    await refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadProducts(),
      loadCustomers(),
      loadSession(),
      loadHeldCarts(),
      loadRecords(),
    ]);
  }

  Future<void> loadProducts({String search = '', int page = 1}) async {
    final gen = state.generation;
    state = state.copyWith(isLoadingCatalog: true, clearCatalogError: true);
    try {
      final res = await _repo.fetchProducts(
        page: page,
        limit: 500,
        search: search,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(
        isLoadingCatalog: false,
        products: res.products,
        totalProductsCount: res.total,
      );
    } catch (e) {
      debugPrint('[SIMPLE BILLING] loadProducts error: $e');
      if (gen != state.generation) return;
      state = state.copyWith(
        isLoadingCatalog: false,
        catalogError: e.toString(),
      );
    }
  }

  void debouncedSearchProducts(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      loadProducts(search: query);
    });
  }

  Future<void> loadCustomers({String search = ''}) async {
    final gen = state.generation;
    state = state.copyWith(isLoadingCustomers: true);
    try {
      final list = await _repo.fetchCustomers(
        search: search,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(isLoadingCustomers: false, customers: list);
    } catch (e) {
      debugPrint('[SIMPLE BILLING] loadCustomers error: $e');
      if (gen != state.generation) return;
      state = state.copyWith(isLoadingCustomers: false);
    }
  }

  Future<void> loadSession() async {
    final gen = state.generation;
    try {
      final session = await _repo.fetchSession(
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      SimpleBillingCustomerModel? matchedCust;
      if (session.customerId != null && session.customerId!.isNotEmpty) {
        matchedCust = state.customers
            .where((c) => c.id == session.customerId)
            .firstOrNull;
      }
      state = state.copyWith(
        cart: session.items,
        selectedCustomer: matchedCust,
      );
    } catch (e) {
      debugPrint('[SIMPLE BILLING] loadSession error: $e');
    }
  }

  void _scheduleSessionSync() {
    _sessionDebounce?.cancel();
    _sessionDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(
        _repo.saveSession(
          items: state.cart,
          customerId: state.selectedCustomer?.id,
          branchId: _activeBranchId,
          accountEmail: _activeAccountEmail,
        ),
      );
    });
  }

  Future<void> loadHeldCarts() async {
    final gen = state.generation;
    try {
      final held = await _repo.fetchHeldCarts(
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(heldCarts: held);
    } catch (e) {
      debugPrint('[SIMPLE BILLING] loadHeldCarts error: $e');
    }
  }

  Future<void> loadRecords({String search = ''}) async {
    final gen = state.generation;
    state = state.copyWith(isLoadingRecords: true, clearRecordsError: true);
    try {
      final list = await _repo.fetchRecords(
        search: search,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(isLoadingRecords: false, records: list);
    } catch (e) {
      debugPrint('[SIMPLE BILLING] loadRecords error: $e');
      if (gen != state.generation) return;
      state = state.copyWith(
        isLoadingRecords: false,
        recordsError: e.toString(),
      );
    }
  }

  void selectCustomer(SimpleBillingCustomerModel? customer) {
    state = state.copyWith(
      selectedCustomer: customer,
      clearSelectedCustomer: customer == null,
    );
    _scheduleSessionSync();
  }

  void setPaymentMode(String mode) {
    state = state.copyWith(paymentMode: mode);
  }

  String? addProductToCart(SimpleBillingProductModel product, {int qty = 1}) {
    final updated = List<SimpleBillingCartItemModel>.from(state.cart);
    final idx = updated.indexWhere((c) => !c.isCustom && c.productId == product.id);
    final existingQty = idx >= 0 ? updated[idx].qty : 0;
    final nextQty = existingQty + qty;
    if (product.stockQuantity > 0 && nextQty > product.stockQuantity) {
      return 'Only ${product.stockQuantity} ${product.unit} available in stock for ${product.name}.';
    }
    if (idx >= 0) {
      updated[idx] = updated[idx].copyWith(qty: nextQty);
    } else {
      updated.add(
        SimpleBillingCartItemModel(
          productId: product.id,
          name: product.name,
          qty: qty,
          rate: product.sellingPrice,
          gstRate: product.gstRate,
          unit: product.unit,
        ),
      );
    }
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
    return null;
  }

  void addCustomItem({
    required String name,
    required int qty,
    required double rate,
    required double gstRate,
    String unit = 'PCS',
  }) {
    final updated = List<SimpleBillingCartItemModel>.from(state.cart)
      ..add(
        SimpleBillingCartItemModel(
          productId: null,
          name: name.trim(),
          qty: qty < 1 ? 1 : qty,
          rate: rate < 0 ? 0 : rate,
          gstRate: gstRate < 0 ? 0 : gstRate,
          unit: unit.trim().isEmpty ? 'PCS' : unit.trim(),
          isCustom: true,
        ),
      );
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
  }

  void addBlankCustomRow() {
    final updated = List<SimpleBillingCartItemModel>.from(state.cart)
      ..add(
        const SimpleBillingCartItemModel(
          productId: null,
          name: '',
          qty: 1,
          rate: 0.0,
          gstRate: 0.0,
          unit: 'Unit',
          isCustom: true,
        ),
      );
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
  }

  void updateItemDetails(int index, {String? name, double? rate}) {
    if (index < 0 || index >= state.cart.length) return;
    final item = state.cart[index];
    final updated = List<SimpleBillingCartItemModel>.from(state.cart);
    updated[index] = item.copyWith(
      name: name ?? item.name,
      rate: rate != null ? (rate < 0 ? 0.0 : rate) : item.rate,
    );
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
  }

  String? updateItemQty(int index, int newQty) {
    if (index < 0 || index >= state.cart.length) return null;
    if (newQty <= 0) {
      removeItem(index);
      return null;
    }
    final item = state.cart[index];
    if (!item.isCustom && item.productId != null) {
      final prod = state.products.where((p) => p.id == item.productId).firstOrNull;
      if (prod != null && prod.stockQuantity > 0 && newQty > prod.stockQuantity) {
        return 'Only ${prod.stockQuantity} ${prod.unit} available in stock.';
      }
    }
    final updated = List<SimpleBillingCartItemModel>.from(state.cart);
    updated[index] = item.copyWith(qty: newQty);
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
    return null;
  }

  void removeItem(int index) {
    if (index < 0 || index >= state.cart.length) return;
    final updated = List<SimpleBillingCartItemModel>.from(state.cart)
      ..removeAt(index);
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
  }

  Future<void> clearCart() async {
    _sessionDebounce?.cancel();
    await _repo.clearSession(
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    state = state.copyWith(cart: const [], clearSelectedCustomer: true);
  }

  Future<SimpleBillingProductModel?> findByBarcodeOrQuery(String code) async {
    final q = code.trim().toLowerCase();
    if (q.isEmpty) return null;
    final local = state.products.where((p) {
      return p.barcode.toLowerCase() == q ||
          p.sku.toLowerCase() == q ||
          p.id.toLowerCase() == q ||
          p.name.toLowerCase() == q;
    }).firstOrNull;
    if (local != null) return local;

    final remote = await _repo.fetchProducts(
      page: 1,
      limit: 20,
      search: code.trim(),
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    return remote.products.where((p) {
      return p.barcode.toLowerCase() == q ||
          p.sku.toLowerCase() == q ||
          p.id.toLowerCase() == q ||
          p.name.toLowerCase() == q;
    }).firstOrNull ??
        remote.products.firstOrNull;
  }

  Future<void> holdCurrentCart({String? label}) async {
    if (state.cart.isEmpty) {
      throw StateError('Cart is empty.');
    }
    final cleanLabel = (label != null && label.trim().isNotEmpty)
        ? label.trim()
        : 'Hold #${state.heldCarts.length + 1}';
    await _repo.saveHeldCart(
      label: cleanLabel,
      customerId: state.selectedCustomer?.id,
      items: state.cart,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    await _repo.clearSession(
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    state = state.copyWith(cart: const [], clearSelectedCustomer: true);
    await loadHeldCarts();
  }

  Future<void> restoreHeldCart(SimpleBillingHeldCartModel held) async {
    SimpleBillingCustomerModel? matchedCust;
    if (held.customerId != null && held.customerId!.isNotEmpty) {
      matchedCust = state.customers
          .where((c) => c.id == held.customerId)
          .firstOrNull;
    }
    await _repo.saveSession(
      items: held.items,
      customerId: held.customerId,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    await _repo.deleteHeldCart(
      heldId: held.id,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    state = state.copyWith(
      cart: held.items,
      selectedCustomer: matchedCust,
      clearSelectedCustomer: matchedCust == null,
    );
    await loadHeldCarts();
  }

  Future<void> deleteHeldCart(String heldId) async {
    await _repo.deleteHeldCart(
      heldId: heldId,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    await loadHeldCarts();
  }

  Future<void> clearAllHeldCarts() async {
    await _repo.clearAllHeldCarts(
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    state = state.copyWith(heldCarts: const []);
  }

  void reBillRecord(SimpleBillingRecordModel record) {
    SimpleBillingCustomerModel? matchedCustomer;
    if (record.customerId != null && record.customerId!.isNotEmpty) {
      for (final c in state.customers) {
        if (c.id == record.customerId) {
          matchedCustomer = c;
          break;
        }
      }
    }
    state = state.copyWith(
      cart: List<SimpleBillingCartItemModel>.from(record.items),
      selectedCustomer: matchedCustomer,
      clearSelectedCustomer: matchedCustomer == null,
      paymentMode: record.paymentMode,
    );
    _scheduleSessionSync();
  }

  Future<void> deleteRecord(String recordId) async {
    await _repo.deleteRecord(
      recordId: recordId,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    state = state.copyWith(
      records: state.records.where((r) => r.id != recordId).toList(),
    );
  }

  Future<void> clearAllRecords() async {
    await _repo.clearAllRecords(
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    state = state.copyWith(records: const []);
  }

  Future<SimpleBillingRecordModel> submitBill() async {
    if (state.isSubmitting) {
      throw StateError('Bill submission already in progress.');
    }
    if (state.cart.isEmpty) {
      throw StateError('Please add at least one item to the bill.');
    }
    if (state.paymentMode == 'Pay Later' && state.selectedCustomer == null) {
      throw StateError('Please select a registered customer for Pay Later.');
    }

    state = state.copyWith(isSubmitting: true);
    try {
      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final created = await _repo.createRecord(
        billNo: state.activeBillNo,
        customerId: state.selectedCustomer?.id,
        customerName: state.selectedCustomer?.name ?? 'Walk-in Customer',
        billDate: dateStr,
        paymentMode: state.paymentMode,
        subtotal: state.subtotal,
        taxTotal: state.taxTotal,
        grandTotal: state.grandTotal,
        items: state.cart,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );

      _sessionDebounce?.cancel();
      await _repo.clearSession(
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      state = state.copyWith(
        cart: const [],
        clearSelectedCustomer: true,
        activeBillNo: created.billNo,
        records: [created, ...state.records],
      );
      unawaited(loadProducts());
      unawaited(loadRecords());
      return created;
    } finally {
      state = state.copyWith(isSubmitting: false);
    }
  }
}

final simpleBillingProvider =
    StateNotifierProvider<SimpleBillingNotifier, SimpleBillingState>((ref) {
  final repo = ref.watch(simpleBillingRepositoryProvider);
  final account = ref.read(activeAccountProvider);
  final branch = ref.read(selectedShowroomScopeProvider);

  final notifier = SimpleBillingNotifier(
    repository: repo,
    accountKey: account.email,
    branchScope: branch,
  );

  ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
    if (prev?.email != next.email) {
      notifier.updateContext(
        accountKey: next.email,
        branchScope: ref.read(selectedShowroomScopeProvider),
      );
    }
  });

  ref.listen<String>(selectedShowroomScopeProvider, (prev, next) {
    if (prev != next) {
      notifier.updateContext(
        accountKey: ref.read(activeAccountProvider).email,
        branchScope: next,
      );
    }
  });

  return notifier;
});

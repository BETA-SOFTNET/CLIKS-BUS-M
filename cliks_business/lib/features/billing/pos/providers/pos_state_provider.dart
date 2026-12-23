import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/providers/subscription_provider.dart';
import '../../sales_invoice/providers/sales_invoice_state_provider.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../../widgets/pos_settings_dialog.dart';
import '../models/pos_models.dart';
import '../repositories/pos_repository.dart';
import '../services/pos_api_service.dart';

class PosState {
  final String accountKey;
  final String branchScope;
  final int generation;

  final bool isLoadingCatalog;
  final String? catalogError;
  final List<PosProductModel> products;
  final int productsTotal;

  final List<PosCategoryModel> categories;
  final List<PosWarehouseModel> warehouses;
  final String selectedWarehouseId; // '' = All / Default
  final Map<String, int> warehouseStock; // product_id -> qty

  final List<PosCustomerModel> customers;
  final bool isLoadingCustomers;
  final PosCustomerModel? selectedCustomer;
  final PosLoyaltySettingsModel loyaltySettings;

  final List<PosCartLineModel> cart;
  final List<PosHeldCartModel> heldCarts;
  final String? activeHeldCartId;
  final String? activeHeldCartLabel;
  final bool isDiscountPercent;
  final double discountValue;
  final double? customGstRatePercent;
  final int loyaltyPointsRedeemed;

  final List<PosOrderModel> orders;
  final bool isLoadingOrders;
  final PosTodaySummaryModel todaySummary;
  final PosSystemSettings settings;

  final bool isCheckingOut;

  const PosState({
    required this.accountKey,
    required this.branchScope,
    required this.generation,
    this.isLoadingCatalog = false,
    this.catalogError,
    this.products = const [],
    this.productsTotal = 0,
    this.categories = const [],
    this.warehouses = const [],
    this.selectedWarehouseId = '',
    this.warehouseStock = const {},
    this.customers = const [],
    this.isLoadingCustomers = false,
    this.selectedCustomer,
    this.loyaltySettings = const PosLoyaltySettingsModel(),
    this.cart = const [],
    this.heldCarts = const [],
    this.activeHeldCartId,
    this.activeHeldCartLabel,
    this.isDiscountPercent = true,
    this.discountValue = 0,
    this.customGstRatePercent,
    this.loyaltyPointsRedeemed = 0,
    this.orders = const [],
    this.isLoadingOrders = false,
    this.todaySummary = const PosTodaySummaryModel(),
    this.settings = const PosSystemSettings(),
    this.isCheckingOut = false,
  });

  factory PosState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return PosState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
    );
  }

  PosState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isLoadingCatalog,
    String? catalogError,
    bool clearCatalogError = false,
    List<PosProductModel>? products,
    int? productsTotal,
    List<PosCategoryModel>? categories,
    List<PosWarehouseModel>? warehouses,
    String? selectedWarehouseId,
    Map<String, int>? warehouseStock,
    List<PosCustomerModel>? customers,
    bool? isLoadingCustomers,
    PosCustomerModel? selectedCustomer,
    bool clearSelectedCustomer = false,
    PosLoyaltySettingsModel? loyaltySettings,
    List<PosCartLineModel>? cart,
    List<PosHeldCartModel>? heldCarts,
    String? activeHeldCartId,
    String? activeHeldCartLabel,
    bool clearActiveHeldCart = false,
    bool? isDiscountPercent,
    double? discountValue,
    double? customGstRatePercent,
    bool clearCustomGstRate = false,
    int? loyaltyPointsRedeemed,
    List<PosOrderModel>? orders,
    bool? isLoadingOrders,
    PosTodaySummaryModel? todaySummary,
    PosSystemSettings? settings,
    bool? isCheckingOut,
  }) {
    return PosState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isLoadingCatalog: isLoadingCatalog ?? this.isLoadingCatalog,
      catalogError: clearCatalogError ? null : (catalogError ?? this.catalogError),
      products: products ?? this.products,
      productsTotal: productsTotal ?? this.productsTotal,
      categories: categories ?? this.categories,
      warehouses: warehouses ?? this.warehouses,
      selectedWarehouseId: selectedWarehouseId ?? this.selectedWarehouseId,
      warehouseStock: warehouseStock ?? this.warehouseStock,
      customers: customers ?? this.customers,
      isLoadingCustomers: isLoadingCustomers ?? this.isLoadingCustomers,
      selectedCustomer: clearSelectedCustomer ? null : (selectedCustomer ?? this.selectedCustomer),
      loyaltySettings: loyaltySettings ?? this.loyaltySettings,
      cart: cart ?? this.cart,
      heldCarts: heldCarts ?? this.heldCarts,
      activeHeldCartId: clearActiveHeldCart ? null : (activeHeldCartId ?? this.activeHeldCartId),
      activeHeldCartLabel: clearActiveHeldCart ? null : (activeHeldCartLabel ?? this.activeHeldCartLabel),
      isDiscountPercent: isDiscountPercent ?? this.isDiscountPercent,
      discountValue: discountValue ?? this.discountValue,
      customGstRatePercent: clearCustomGstRate ? null : (customGstRatePercent ?? this.customGstRatePercent),
      loyaltyPointsRedeemed: loyaltyPointsRedeemed ?? this.loyaltyPointsRedeemed,
      orders: orders ?? this.orders,
      isLoadingOrders: isLoadingOrders ?? this.isLoadingOrders,
      todaySummary: todaySummary ?? this.todaySummary,
      settings: settings ?? this.settings,
      isCheckingOut: isCheckingOut ?? this.isCheckingOut,
    );
  }

  int effectiveStock(PosProductModel product) {
    if (selectedWarehouseId.isNotEmpty && warehouseStock.isNotEmpty) {
      return warehouseStock[product.id] ?? 0;
    }
    return product.stockQuantity;
  }

  int cartQuantityFor(String productId) {
    for (final line in cart) {
      if (line.product.id == productId) return line.quantity;
    }
    return 0;
  }

  int availableStock(PosProductModel product) {
    final rem = effectiveStock(product) - cartQuantityFor(product.id);
    return rem < 0 ? 0 : rem;
  }

  double get subtotal => cart.fold(0.0, (s, l) => s + l.lineSubtotal);

  double get discountAmount {
    if (cart.isEmpty || discountValue <= 0) return 0.0;
    if (isDiscountPercent) {
      return subtotal * (discountValue.clamp(0.0, 100.0) / 100.0);
    }
    return discountValue.clamp(0.0, subtotal);
  }

  double get discountRatio => subtotal > 0 ? (discountAmount / subtotal) : 0.0;

  double get taxableAmount => (subtotal - discountAmount).clamp(0.0, double.infinity);

  double get taxTotal {
    if (cart.isEmpty) return 0.0;
    if (customGstRatePercent != null) {
      return taxableAmount * (customGstRatePercent! / 100.0);
    }
    return cart.fold<double>(0.0, (sum, line) {
      final lineBase = line.lineSubtotal * (1 - discountRatio);
      return sum + (lineBase * (line.product.gstRate / 100.0));
    });
  }

  double get loyaltyDiscountAmount =>
      loyaltyPointsRedeemed * loyaltySettings.pointValue;

  double get rawTotal =>
      (taxableAmount + taxTotal - loyaltyDiscountAmount).clamp(0.0, double.infinity);

  double get roundOff => rawTotal.roundToDouble() - rawTotal;

  double get payableAmount => rawTotal.roundToDouble();

  int get allocatedPointsPreview {
    if (!loyaltySettings.enabled || cart.isEmpty || selectedCustomer == null) {
      return 0;
    }
    final eligibleBase = (taxableAmount + taxTotal).roundToDouble();
    if (eligibleBase < loyaltySettings.minOrderSpend || eligibleBase <= 0) {
      return 0;
    }
    final divisor = loyaltySettings.rsPer1Point > 0
        ? loyaltySettings.rsPer1Point
        : 100.0;
    final basePts = loyaltySettings.roundDownPoints
        ? (eligibleBase / divisor).floor()
        : (eligibleBase / divisor).round();
    final mult = loyaltySettings.multiplierForCustomer(selectedCustomer);
    final pts = loyaltySettings.roundDownPoints
        ? (basePts * mult).floor()
        : (basePts * mult).round();
    return pts < 0 ? 0 : pts;
  }

  int get maxRedeemablePoints {
    if (!loyaltySettings.enabled || selectedCustomer == null || cart.isEmpty) {
      return 0;
    }
    final avail = selectedCustomer!.pointsBalance;
    if (avail <= 0) return 0;
    var cap = avail;
    if (loyaltySettings.maxClaimPercent > 0 &&
        loyaltySettings.maxClaimPercent < 100) {
      final byAvailPct =
          (avail * (loyaltySettings.maxClaimPercent / 100.0)).floor();
      if (byAvailPct < cap) cap = byAvailPct;
    }
    final billBeforeRedeem = (taxableAmount + taxTotal).roundToDouble();
    if (billBeforeRedeem > 0 && loyaltySettings.pointValue > 0) {
      final maxDiscountCurrency =
          billBeforeRedeem * (loyaltySettings.maxClaimPercent / 100.0);
      final byBill = (maxDiscountCurrency / loyaltySettings.pointValue).floor();
      if (byBill < cap) cap = byBill;
    }
    return cap < 0 ? 0 : cap;
  }
}

final posRepositoryProvider = Provider<PosRepository>((ref) {
  return PosRepository();
});

class PosStateNotifier extends StateNotifier<PosState> {
  final PosRepository _repo;
  final Ref? ref;
  bool _initialized = false;
  Timer? _sessionSyncTimer;

  @override
  void dispose() {
    _sessionSyncTimer?.cancel();
    super.dispose();
  }

  void _scheduleSessionSync() {
    _sessionSyncTimer?.cancel();
    _sessionSyncTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      unawaited(
        _repo.syncSession(
          cart: state.cart.map((c) => c.toSessionJson()).toList(),
          heldCarts: state.heldCarts,
          customerId: state.selectedCustomer?.id,
          discountValue: state.discountValue,
          isDiscountPercent: state.isDiscountPercent,
          loyaltyPointsRedeemed: state.loyaltyPointsRedeemed,
          branchId: _activeBranchId,
          accountEmail: _activeAccountEmail,
        ),
      );
    });
  }

  PosStateNotifier({
    required PosRepository repository,
    String accountKey = '',
    String branchScope = 'All Showrooms',
    this.ref,
  })  : _repo = repository,
        super(
          PosState.fresh(
            accountKey: accountKey,
            branchScope: branchScope,
            generation: 0,
          ),
        );

  String? get _activeBranchId {
    final b = state.branchScope.trim();
    if (b.isEmpty || b == 'All Showrooms') return null;
    return b;
  }

  String? get _activeAccountEmail {
    final a = state.accountKey.trim();
    return a.isEmpty ? null : a;
  }

  void updateContext({
    required String accountKey,
    required String branchScope,
  }) {
    final normAcc = accountKey.trim().toLowerCase();
    final normBranch =
        branchScope.trim().isEmpty ? 'All Showrooms' : branchScope.trim();
    if (normAcc == state.accountKey && normBranch == state.branchScope) return;

    if (normAcc != state.accountKey && state.accountKey.isNotEmpty) {
      PosApiService.invalidateAuthCache(state.accountKey);
    }

    state = PosState.fresh(
      accountKey: normAcc,
      branchScope: normBranch,
      generation: state.generation + 1,
    );
    _initialized = false;
    initializeIfNeeded();
  }

  Future<void> initializeIfNeeded() async {
    if (_initialized) return;
    _initialized = true;
    await refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadCatalog(),
      loadCategories(),
      loadWarehouses(),
      loadCustomers(),
      loadLoyaltySettings(),
      loadTodaySummary(),
      loadOrders(),
      loadSession(),
      loadSettings(),
    ]);
  }

  Future<void> loadCatalog({String search = '', String category = ''}) async {
    final gen = state.generation;
    state = state.copyWith(isLoadingCatalog: true, clearCatalogError: true);
    try {
      final pageRes = await _repo.fetchProducts(
        page: 1,
        limit: 500,
        search: search,
        category: category,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(
        isLoadingCatalog: false,
        products: pageRes.products,
        productsTotal: pageRes.total,
      );
    } catch (e) {
      if (gen != state.generation) return;
      state = state.copyWith(
        isLoadingCatalog: false,
        catalogError: e.toString(),
      );
    }
  }

  Future<void> loadCategories() async {
    final gen = state.generation;
    try {
      final cats = await _repo.fetchCategories(
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(categories: cats);
    } catch (_) {}
  }

  Future<void> loadWarehouses() async {
    final gen = state.generation;
    try {
      final list = await _repo.fetchWarehouses(
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(warehouses: list);
    } catch (_) {}
  }

  Future<void> selectWarehouse(String warehouseId) async {
    final gen = state.generation;
    state = state.copyWith(selectedWarehouseId: warehouseId, warehouseStock: const {});
    if (warehouseId.isEmpty) return;

    try {
      final stockMap = await _repo.fetchWarehouseStock(
        warehouseId: warehouseId,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(warehouseStock: stockMap);
    } catch (_) {}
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
      debugPrint('[POS STATE] loadCustomers failed: $e');
      if (gen != state.generation) return;
      state = state.copyWith(isLoadingCustomers: false);
    }
  }

  Future<PosCustomerModel> registerCustomer({
    required String name,
    String phone = '',
    String email = '',
    String bnxmail = '',
    String gstin = '',
    String address = '',
  }) async {
    final created = await _repo.createCustomer(
      name: name,
      phone: phone,
      email: email,
      bnxmail: bnxmail,
      gstin: gstin,
      address: address,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    await loadCustomers();
    selectCustomer(created);
    return created;
  }

  Future<void> selectCustomer(PosCustomerModel? customer) async {
    state = state.copyWith(
      selectedCustomer: customer,
      clearSelectedCustomer: customer == null,
      loyaltyPointsRedeemed: 0,
    );
    _scheduleSessionSync();
    if (customer == null) return;

    final lookupEmail = customer.email.trim().isNotEmpty
        ? customer.email.trim()
        : customer.bnxmail.trim();
    final lookupQuery = lookupEmail.isNotEmpty
        ? lookupEmail
        : (customer.phone.trim().isNotEmpty
            ? customer.phone.trim()
            : customer.name.trim());

    PosCustomerModel? lookedUp;
    try {
      lookedUp = await _repo.lookupCustomerByBnxMail(
        email: lookupEmail,
        query: lookupQuery,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
    } catch (_) {}

    int? livePts = lookedUp?.pointsBalance;
    if (livePts == null || livePts == 0) {
      final fallbackPts = await _repo.fetchCustomerLoyaltyBalance(
        search: customer.phone.isNotEmpty ? customer.phone : customer.name,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (fallbackPts != null && fallbackPts > (livePts ?? 0)) {
        livePts = fallbackPts;
      }
    }

    if (state.selectedCustomer?.id == customer.id) {
      final updatedCustomer = PosCustomerModel(
        id: customer.id,
        custCode: customer.custCode,
        name: customer.name,
        phone: customer.phone.isNotEmpty ? customer.phone : (lookedUp?.phone ?? ''),
        email: customer.email.isNotEmpty ? customer.email : (lookedUp?.email ?? ''),
        bnxmail: customer.bnxmail,
        gstin: customer.gstin,
        address: customer.address,
        pointsBalance: livePts ?? customer.pointsBalance,
        creditLimit: (lookedUp != null && lookedUp.creditLimit > 0)
            ? lookedUp.creditLimit
            : customer.creditLimit,
        outstandingBalance: lookedUp?.outstandingBalance ?? customer.outstandingBalance,
      );
      final updatedList = state.customers
          .map((c) => c.id == customer.id ? updatedCustomer : c)
          .toList();
      state = state.copyWith(
        selectedCustomer: updatedCustomer,
        customers: updatedList,
      );
    }
  }

  Future<void> loadLoyaltySettings() async {
    final gen = state.generation;
    final ls = await _repo.fetchLoyaltySettings(
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    if (gen != state.generation) return;
    state = state.copyWith(loyaltySettings: ls);
  }

  Future<void> loadTodaySummary() async {
    final gen = state.generation;
    try {
      final summary = await _repo.fetchTodaySummary(
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(todaySummary: summary);
    } catch (_) {}
  }

  Future<void> loadOrders() async {
    final gen = state.generation;
    state = state.copyWith(isLoadingOrders: true);
    try {
      final list = await _repo.fetchOrders(
        page: 1,
        limit: 50,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(isLoadingOrders: false, orders: list);
    } catch (_) {
      if (gen != state.generation) return;
      state = state.copyWith(isLoadingOrders: false);
    }
  }

  Future<void> loadSession() async {
    final gen = state.generation;
    final session = await _repo.fetchSession(
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    if (gen != state.generation) return;
    state = state.copyWith(heldCarts: session.heldCarts);
  }

  Future<void> loadSettings() async {
    final gen = state.generation;
    final s = await _repo.fetchSettings(
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    if (gen != state.generation || s == null) return;
    state = state.copyWith(settings: s);
  }

  Future<void> saveSettings(PosSystemSettings settings) async {
    final access = ref?.read(subscriptionAccessProvider);
    final previous = state.settings;
    if (settings.kioskModeEnabled && !previous.kioskModeEnabled) {
      await access?.requireTier(BusinessTier.growth, 'Kiosk mode');
    }
    if (settings.kioskStoreTitle != previous.kioskStoreTitle ||
        settings.kioskSubtitle != previous.kioskSubtitle ||
        settings.kioskEmoji != previous.kioskEmoji ||
        settings.kioskHeaderColor != previous.kioskHeaderColor ||
        settings.kioskAccentColor != previous.kioskAccentColor) {
      await access?.requireTier(BusinessTier.elite, 'Kiosk customization');
    }
    state = state.copyWith(settings: settings);
    await _repo.saveSettings(
      settings: settings,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
  }

  Future<PosProductModel> quickRegisterProduct({
    required String name,
    required String barcode,
    required String category,
    required double sellingPrice,
    required double purchasePrice,
    required double gstRate,
    required int stockQuantity,
    String imageUrl = '',
  }) async {
    final created = await _repo.createProduct(
      name: name,
      barcode: barcode,
      category: category,
      sellingPrice: sellingPrice,
      purchasePrice: purchasePrice,
      gstRate: gstRate,
      stockQuantity: stockQuantity,
      imageUrl: imageUrl,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    await loadCatalog();
    return created;
  }

  Future<void> adjustProductStock({
    required PosProductModel product,
    required String adjustmentType,
    required int quantity,
    String reason = 'Manual POS adjustment',
  }) async {
    final stockId = product.id;
    await _repo.adjustStock(
      stockId: stockId,
      productId: product.id,
      adjustmentType: adjustmentType,
      quantity: quantity,
      reason: reason,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
    await loadCatalog();
  }

  Future<PosProductAnalyticsModel> getProductAnalytics(String productId) {
    return _repo.fetchProductAnalytics(
      productId: productId,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );
  }

  Future<PosProductModel?> findByBarcodeOrQuery(String code) async {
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
    return remote.products.firstOrNull;
  }

  // ─── CART OPERATIONS (LOCAL UNTIL CHECKOUT OR HOLD) ───

  String? addToCart(PosProductModel product) {
    if (state.availableStock(product) <= 0) {
      return 'Insufficient stock for ${product.name}.';
    }
    final updated = List<PosCartLineModel>.from(state.cart);
    final idx = updated.indexWhere((c) => c.product.id == product.id);
    if (idx >= 0) {
      updated[idx] = PosCartLineModel(
        product: updated[idx].product,
        quantity: updated[idx].quantity + 1,
      );
    } else {
      updated.add(PosCartLineModel(product: product, quantity: 1));
    }
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
    return null;
  }

  String? incrementCart(int index) {
    if (index < 0 || index >= state.cart.length) return null;
    final line = state.cart[index];
    if (state.availableStock(line.product) <= 0) {
      return 'Maximum available stock (${state.effectiveStock(line.product)}) reached.';
    }
    final updated = List<PosCartLineModel>.from(state.cart);
    updated[index] = PosCartLineModel(product: line.product, quantity: line.quantity + 1);
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
    return null;
  }

  void decrementCart(int index) {
    if (index < 0 || index >= state.cart.length) return;
    final line = state.cart[index];
    final updated = List<PosCartLineModel>.from(state.cart);
    if (line.quantity > 1) {
      updated[index] = PosCartLineModel(product: line.product, quantity: line.quantity - 1);
    } else {
      updated.removeAt(index);
    }
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
  }

  void removeCartItem(int index) {
    if (index < 0 || index >= state.cart.length) return;
    final updated = List<PosCartLineModel>.from(state.cart)..removeAt(index);
    state = state.copyWith(cart: updated);
    _scheduleSessionSync();
  }

  void clearCart() {
    state = state.copyWith(
      cart: const [],
      discountValue: 0,
      loyaltyPointsRedeemed: 0,
      clearCustomGstRate: true,
      clearActiveHeldCart: true,
    );
    _scheduleSessionSync();
  }

  void startNewEmptyCart() {
    state = state.copyWith(
      cart: const [],
      discountValue: 0,
      loyaltyPointsRedeemed: 0,
      clearCustomGstRate: true,
      clearSelectedCustomer: true,
      clearActiveHeldCart: true,
    );
    _scheduleSessionSync();
  }

  void setDiscount({required bool isPercent, required double value}) {
    state = state.copyWith(
      isDiscountPercent: isPercent,
      discountValue: value < 0 ? 0 : value,
    );
    _scheduleSessionSync();
  }

  void setCustomGstRate(double? ratePercent) {
    state = state.copyWith(
      customGstRatePercent: ratePercent,
      clearCustomGstRate: ratePercent == null,
    );
    _scheduleSessionSync();
  }

  void setLoyaltyPointsRedeemed(int points) {
    final maxPts = state.maxRedeemablePoints;
    state = state.copyWith(loyaltyPointsRedeemed: points.clamp(0, maxPts));
    _scheduleSessionSync();
  }

  Future<void> holdCurrentCart({String label = 'Counter 1 Hold'}) async {
    if (state.cart.isEmpty) {
      throw StateError('Cart is empty.');
    }
    final cleanLabel = label.trim().isEmpty ? 'Held Cart' : label.trim();
    final oldHeldId = state.activeHeldCartId;
    if (oldHeldId != null && oldHeldId.isNotEmpty) {
      try {
        await _repo.deleteHeldCart(
          heldId: oldHeldId,
          branchId: _activeBranchId,
          accountEmail: _activeAccountEmail,
        );
      } catch (_) {}
    }

    final rawItems = state.cart.map((c) => c.toSessionJson()).toList();
    final createdId = await _repo.holdCart(
      cart: rawItems,
      customerId: state.selectedCustomer?.id,
      label: cleanLabel,
      branchId: _activeBranchId,
      accountEmail: _activeAccountEmail,
    );

    final newId = createdId.isNotEmpty
        ? createdId
        : (oldHeldId != null && oldHeldId.isNotEmpty
            ? oldHeldId
            : DateTime.now().millisecondsSinceEpoch.toString());

    final newHeld = PosHeldCartModel(
      id: newId,
      label: cleanLabel,
      customerId: state.selectedCustomer?.id,
      customerName: state.selectedCustomer?.name,
      rawItems: rawItems,
      createdAt: DateTime.now(),
    );

    final remaining = state.heldCarts
        .where((h) => h.id != oldHeldId && h.id != newId)
        .toList();
    final optimisticHeld = [...remaining, newHeld];

    state = state.copyWith(
      heldCarts: optimisticHeld,
      cart: const [],
      discountValue: 0,
      loyaltyPointsRedeemed: 0,
      clearCustomGstRate: true,
      clearSelectedCustomer: true,
      clearActiveHeldCart: true,
    );
    _scheduleSessionSync();

    final gen = state.generation;
    try {
      final session = await _repo.fetchSession(
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      if (session.heldCarts.isNotEmpty) {
        state = state.copyWith(heldCarts: session.heldCarts);
      }
    } catch (_) {}
  }

  Future<void> restoreHeldCart(PosHeldCartModel held) async {
    final restored = <PosCartLineModel>[];
    for (final raw in held.rawItems) {
      final pid =
          (raw['product_id'] ?? raw['productId'] ?? raw['id'] ?? '').toString().trim();
      final qtyRaw = raw['qty'] ?? raw['quantity'] ?? 1;
      final qty =
          (qtyRaw is num ? qtyRaw.toInt() : (int.tryParse(qtyRaw.toString()) ?? 1))
              .clamp(1, 999999);
      final prod = pid.isNotEmpty
          ? state.products.where((p) => p.id == pid).firstOrNull
          : null;
      if (prod != null) {
        final avail = state.effectiveStock(prod);
        final safeQty = avail > 0 ? qty.clamp(1, avail) : qty;
        restored.add(PosCartLineModel(product: prod, quantity: safeQty));
      } else {
        final fallbackRate = raw['rate'] ?? raw['price'] ?? raw['selling_price'] ?? 0;
        final fallbackGst = raw['gst_rate'] ?? raw['gstRate'] ?? 0;
        final rateNum = fallbackRate is num
            ? fallbackRate.toDouble()
            : (double.tryParse(fallbackRate.toString()) ?? 0.0);
        final gstNum = fallbackGst is num
            ? fallbackGst.toDouble()
            : (double.tryParse(fallbackGst.toString()) ?? 0.0);
        restored.add(
          PosCartLineModel(
            product: PosProductModel(
              id: pid.isNotEmpty ? pid : 'held_${restored.length}',
              name: (raw['name'] ?? raw['product_name'] ?? 'Item').toString(),
              sku: (raw['sku'] ?? '').toString(),
              barcode: (raw['barcode'] ?? '').toString(),
              category: (raw['category'] ?? 'General').toString(),
              sellingPrice: rateNum,
              gstRate: gstNum,
              stockQuantity: qty,
              unit: (raw['unit'] ?? 'PCS').toString(),
            ),
            quantity: qty,
          ),
        );
      }
    }
    PosCustomerModel? matchedCustomer;
    if (held.customerId != null && held.customerId!.isNotEmpty) {
      matchedCustomer =
          state.customers.where((c) => c.id == held.customerId).firstOrNull;
    }
    state = state.copyWith(
      cart: restored,
      activeHeldCartId: held.id,
      activeHeldCartLabel: held.label,
      selectedCustomer: matchedCustomer,
      clearSelectedCustomer: matchedCustomer == null,
    );
  }

  Future<void> deleteHeldCart(String heldId) async {
    if (heldId.isEmpty) return;
    final remaining = state.heldCarts.where((h) => h.id != heldId).toList();
    if (state.activeHeldCartId == heldId) {
      state = state.copyWith(
        heldCarts: remaining,
        clearActiveHeldCart: true,
      );
    } else {
      state = state.copyWith(heldCarts: remaining);
    }
    try {
      await _repo.deleteHeldCart(
        heldId: heldId,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      await loadSession();
    } on PosApiException catch (e) {
      if (!e.isNotFound) rethrow;
      await _repo.syncSession(
        cart: state.cart.map((c) => c.toSessionJson()).toList(),
        heldCarts: remaining,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
    }
  }

  Future<void> renameHeldCart(PosHeldCartModel held, String newLabel) async {
    final clean = newLabel.trim();
    if (clean.isEmpty) return;
    final updatedList = state.heldCarts
        .map(
          (h) => h.id == held.id
              ? PosHeldCartModel(
                  id: h.id,
                  label: clean,
                  customerId: h.customerId,
                  customerName: h.customerName,
                  rawItems: h.rawItems,
                  createdAt: h.createdAt,
                )
              : h,
        )
        .toList();
    state = state.copyWith(
      heldCarts: updatedList,
      activeHeldCartLabel:
          state.activeHeldCartId == held.id ? clean : state.activeHeldCartLabel,
    );
    try {
      if (held.id.isNotEmpty) {
        await _repo.deleteHeldCart(
          heldId: held.id,
          branchId: _activeBranchId,
          accountEmail: _activeAccountEmail,
        );
      }
      await _repo.holdCart(
        cart: held.rawItems,
        customerId: held.customerId,
        label: clean,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      await loadSession();
    } on PosApiException catch (e) {
      if (!e.isNotFound) rethrow;
      await _repo.syncSession(
        cart: state.cart.map((c) => c.toSessionJson()).toList(),
        heldCarts: updatedList,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
    }
  }

  Future<PosOrderModel> checkout({
    required String paymentMode,
    List<Map<String, dynamic>>? paymentSplits,
  }) async {
    if (state.isCheckingOut) {
      throw StateError('Checkout already in progress.');
    }
    if (state.cart.isEmpty) {
      throw StateError('Cart is empty.');
    }
    if (paymentMode.toLowerCase() == 'credit') {
      final cust = state.selectedCustomer;
      if (cust == null) {
        throw StateError('Please select a registered customer for Credit billing.');
      }
      if (cust.creditLimit > 0 &&
          (cust.outstandingBalance + state.payableAmount) > cust.creditLimit) {
        throw StateError(
          'Credit limit exceeded (Available: ₹${(cust.creditLimit - cust.outstandingBalance).toStringAsFixed(0)}).',
        );
      }
    }

    final generation = state.generation;
    state = state.copyWith(isCheckingOut: true);
    try {
      final access = ref?.read(subscriptionAccessProvider);
      await access?.requireTier(
        state.loyaltyPointsRedeemed > 0 ? BusinessTier.standard : BusinessTier.micro,
        state.loyaltyPointsRedeemed > 0 ? 'Loyalty points' : 'POS checkout',
      );
      if (!mounted || generation != state.generation) {
        throw StateError('The account or branch changed. Open checkout again.');
      }
      Future<PosOrderModel> submit() => _repo.checkout(
        customerId: state.selectedCustomer?.id,
        customerName: state.selectedCustomer?.name ?? 'Walk-in Customer',
        paymentMode: paymentMode,
        paymentSplits: paymentSplits,
        subtotal: state.subtotal,
        discountAmount: state.discountAmount,
        taxTotal: state.taxTotal,
        grandTotal: state.payableAmount,
        amountPaid: paymentMode.toLowerCase() == 'credit' ? 0 : state.payableAmount,
        loyaltyPointsRedeemed: state.loyaltyPointsRedeemed,
        items: state.cart
            .map((c) => c.toCheckoutJson(discountRatio: state.discountRatio))
            .toList(),
        warehouseId: state.selectedWarehouseId.isNotEmpty
            ? state.selectedWarehouseId
            : null,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      final checkedOutCustomer = state.selectedCustomer;
      final sales = ref?.read(salesInvoiceStateProvider.notifier);
      final order = sales == null
          ? await submit()
          : await sales.createWithinSalesQuota(submit);
      if (!mounted || generation != state.generation) return order;

      // Immediately reflect updated loyalty points returned by POST /pos/checkout
      if (checkedOutCustomer != null && order.finalLoyaltyPoints != null) {
        final updatedCustomer = PosCustomerModel(
          id: checkedOutCustomer.id,
          custCode: checkedOutCustomer.custCode,
          name: checkedOutCustomer.name,
          phone: checkedOutCustomer.phone,
          email: checkedOutCustomer.email,
          bnxmail: checkedOutCustomer.bnxmail,
          gstin: checkedOutCustomer.gstin,
          address: checkedOutCustomer.address,
          pointsBalance: order.finalLoyaltyPoints!,
          creditLimit: checkedOutCustomer.creditLimit,
          outstandingBalance: checkedOutCustomer.outstandingBalance,
        );
        state = state.copyWith(
          selectedCustomer: updatedCustomer,
          customers: state.customers
              .map((c) => c.id == updatedCustomer.id ? updatedCustomer : c)
              .toList(),
        );
        await _repo.syncCustomerLoyaltyPoints(
          customerId: checkedOutCustomer.id,
          loyaltyPoints: order.finalLoyaltyPoints!,
          branchId: _activeBranchId,
          accountEmail: _activeAccountEmail,
        );
      }

      clearCart();
      await Future.wait([
        loadTodaySummary(),
        loadOrders(),
        loadCatalog(),
        loadCustomers(),
        loadLoyaltySettings(),
        if (state.selectedWarehouseId.isNotEmpty)
          selectWarehouse(state.selectedWarehouseId),
      ]);
      if (checkedOutCustomer != null && mounted && generation == state.generation) {
        await selectCustomer(checkedOutCustomer);
        if (order.finalLoyaltyPoints != null &&
            mounted &&
            generation == state.generation &&
            state.selectedCustomer?.id == checkedOutCustomer.id) {
          final currentSel = state.selectedCustomer!;
          if (currentSel.pointsBalance == 0 && order.finalLoyaltyPoints! > 0) {
            final synced = PosCustomerModel(
              id: currentSel.id,
              custCode: currentSel.custCode,
              name: currentSel.name,
              phone: currentSel.phone,
              email: currentSel.email,
              bnxmail: currentSel.bnxmail,
              gstin: currentSel.gstin,
              address: currentSel.address,
              pointsBalance: order.finalLoyaltyPoints!,
              creditLimit: currentSel.creditLimit,
              outstandingBalance: currentSel.outstandingBalance,
            );
            state = state.copyWith(
              selectedCustomer: synced,
              customers: state.customers
                  .map((c) => c.id == synced.id ? synced : c)
                  .toList(),
            );
          }
        }
      }
      return order;
    } finally {
      if (mounted && generation == state.generation) {
        state = state.copyWith(isCheckingOut: false);
      }
    }
  }
}

final posStateProvider = StateNotifierProvider<PosStateNotifier, PosState>((ref) {
  final repo = ref.watch(posRepositoryProvider);
  final account = ref.read(activeAccountProvider);
  final branch = ref.read(selectedShowroomScopeProvider);

  final notifier = PosStateNotifier(
    repository: repo,
    ref: ref,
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

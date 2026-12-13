import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/gst_models.dart';
import '../repositories/gst_repository.dart';
import '../services/gst_api_service.dart';

enum GstLoadStatus { initial, loading, loaded, error }

class GstResourceState<T> {
  final T data;
  final GstLoadStatus status;
  final String? error;
  final DateTime? lastFetchedAt;

  const GstResourceState({
    required this.data,
    this.status = GstLoadStatus.initial,
    this.error,
    this.lastFetchedAt,
  });

  bool get isLoading => status == GstLoadStatus.loading;
  bool get hasError => status == GstLoadStatus.error;
  bool get isLoaded => status == GstLoadStatus.loaded;

  bool isStale([Duration maxAge = const Duration(minutes: 2)]) {
    if (lastFetchedAt == null) return true;
    return DateTime.now().difference(lastFetchedAt!) > maxAge;
  }

  GstResourceState<T> copyWith({
    T? data,
    GstLoadStatus? status,
    String? error,
    bool clearError = false,
    DateTime? lastFetchedAt,
  }) {
    return GstResourceState<T>(
      data: data ?? this.data,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
    );
  }
}

class GstState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isSubmitting;
  final String selectedFy;
  final GstResourceState<List<GstInvoiceModel>> invoices;
  final GstResourceState<List<GstInvoiceModel>> billingInvoices;
  final GstResourceState<List<GstReconciliationModel>> reconciliations;
  final GstResourceState<Gstr3bSummaryModel> gstr3b;
  final GstResourceState<Gstr9SummaryModel> gstr9;
  final GstResourceState<List<GstEwayBillModel>> eways;
  final GstResourceState<GstSettingsModel> settings;
  final GstResourceState<GstBusinessProfileModel> profile;
  final GstResourceState<List<GstCustomerModel>> customers;
  final GstResourceState<List<GstProductModel>> inventory;
  final GstResourceState<List<GstSupplierModel>> suppliers;

  const GstState({
    this.accountKey = '',
    this.branchScope = 'All Showrooms',
    this.generation = 0,
    this.isSubmitting = false,
    this.selectedFy = '2025-26',
    this.invoices = const GstResourceState(data: []),
    this.billingInvoices = const GstResourceState(data: []),
    this.reconciliations = const GstResourceState(data: []),
    this.gstr3b = const GstResourceState(data: Gstr3bSummaryModel()),
    this.gstr9 = const GstResourceState(
      data: Gstr9SummaryModel(financialYear: '2025-26'),
    ),
    this.eways = const GstResourceState(data: []),
    this.settings = const GstResourceState(data: GstSettingsModel()),
    this.profile = const GstResourceState(data: GstBusinessProfileModel()),
    this.customers = const GstResourceState(data: []),
    this.inventory = const GstResourceState(data: []),
    this.suppliers = const GstResourceState(data: []),
  });

  factory GstState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
    String selectedFy = '2025-26',
  }) {
    return GstState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
      selectedFy: selectedFy,
      gstr9: GstResourceState(
        data: Gstr9SummaryModel(financialYear: selectedFy),
      ),
    );
  }

  /// Active GSTR-1 invoices: combines /gst/invoices and non-duplicate /billing/invoices
  /// while excluding cancelled invoices from taxable totals.
  List<GstInvoiceModel> get activeSalesInvoices {
    final seen = <String>{};
    final combined = <GstInvoiceModel>[];
    for (final inv in invoices.data) {
      final key = inv.invoiceNumber.trim().isNotEmpty
          ? inv.invoiceNumber.trim().toUpperCase()
          : inv.id;
      if (key.isNotEmpty) seen.add(key);
      combined.add(inv);
    }
    for (final bInv in billingInvoices.data) {
      final key = bInv.invoiceNumber.trim().isNotEmpty
          ? bInv.invoiceNumber.trim().toUpperCase()
          : bInv.id;
      if (key.isNotEmpty && seen.contains(key)) continue;
      if (key.isNotEmpty) seen.add(key);
      combined.add(bInv);
    }
    return combined;
  }

  List<GstInvoiceModel> get _nonCancelledSales =>
      activeSalesInvoices.where((i) => !i.isCancelled).toList();

  double get gstr1TotalTaxableSales =>
      _nonCancelledSales.fold<double>(0.0, (s, i) => s + i.taxableValue);

  double get gstr1TotalOutputGst =>
      _nonCancelledSales.fold<double>(0.0, (s, i) => s + i.totalGst);

  double get gstr1TotalIgst =>
      _nonCancelledSales.fold<double>(0.0, (s, i) => s + i.igst);

  double get gstr1TotalCgstSgst =>
      _nonCancelledSales.fold<double>(0.0, (s, i) => s + i.cgst + i.sgst);

  int get gstr1B2bCount =>
      _nonCancelledSales.where((i) => i.invoiceType == 'B2B').length;

  int get gstr1B2cCount =>
      _nonCancelledSales.where((i) => i.invoiceType == 'B2C').length;

  int get gstr1ExportCount =>
      _nonCancelledSales.where((i) => i.invoiceType == 'EXPORT').length;

  int get gstr1TotalCount => _nonCancelledSales.length;

  double get gstr2TotalPurchaseOutlay =>
      reconciliations.data.fold<double>(0.0, (s, r) => s + r.invoiceAmount);

  double get gstr2TotalInputGst =>
      reconciliations.data.fold<double>(0.0, (s, r) => s + r.totalGst);

  double get gstr2EligibleItc =>
      reconciliations.data.fold<double>(0.0, (s, r) => s + r.eligibleItc);

  int get gstr2VerifiedCount => reconciliations.data
      .where(
        (r) =>
            r.status == 'VERIFIED' ||
            r.status == 'MATCHED' ||
            r.status == 'RECONCILED',
      )
      .length;

  String get effectiveGstin {
    if (settings.data.gstin.isNotEmpty) return settings.data.gstin;
    return profile.data.gstin;
  }

  String get effectiveBusinessName {
    if (settings.data.legalName.isNotEmpty) return settings.data.legalName;
    return profile.data.businessName;
  }

  String get effectiveStateName {
    if (settings.data.stateName.isNotEmpty) return settings.data.stateName;
    return profile.data.stateName;
  }

  String get effectiveStateCode {
    if (settings.data.stateCode.isNotEmpty) return settings.data.stateCode;
    return profile.data.stateCode;
  }

  GstState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isSubmitting,
    String? selectedFy,
    GstResourceState<List<GstInvoiceModel>>? invoices,
    GstResourceState<List<GstInvoiceModel>>? billingInvoices,
    GstResourceState<List<GstReconciliationModel>>? reconciliations,
    GstResourceState<Gstr3bSummaryModel>? gstr3b,
    GstResourceState<Gstr9SummaryModel>? gstr9,
    GstResourceState<List<GstEwayBillModel>>? eways,
    GstResourceState<GstSettingsModel>? settings,
    GstResourceState<GstBusinessProfileModel>? profile,
    GstResourceState<List<GstCustomerModel>>? customers,
    GstResourceState<List<GstProductModel>>? inventory,
    GstResourceState<List<GstSupplierModel>>? suppliers,
  }) {
    return GstState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      selectedFy: selectedFy ?? this.selectedFy,
      invoices: invoices ?? this.invoices,
      billingInvoices: billingInvoices ?? this.billingInvoices,
      reconciliations: reconciliations ?? this.reconciliations,
      gstr3b: gstr3b ?? this.gstr3b,
      gstr9: gstr9 ?? this.gstr9,
      eways: eways ?? this.eways,
      settings: settings ?? this.settings,
      profile: profile ?? this.profile,
      customers: customers ?? this.customers,
      inventory: inventory ?? this.inventory,
      suppliers: suppliers ?? this.suppliers,
    );
  }
}

class GstStateNotifier extends StateNotifier<GstState> {
  final GstRepository _repo;
  bool _initialized = false;
  int _lastActiveTab = 2;

  GstStateNotifier(this._repo, {String accountKey = '', String branchScope = 'All Showrooms'})
      : super(GstState.fresh(
          accountKey: accountKey,
          branchScope: branchScope,
          generation: 1,
        ));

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
    state = GstState.fresh(
      accountKey: normAcct,
      branchScope: normBranch,
      generation: state.generation + 1,
      selectedFy: state.selectedFy,
    );
    _initialized = false;
    if (normAcct.isNotEmpty) {
      initializeIfNeeded(activeTabIndex: _lastActiveTab);
    }
  }

  Future<void> initializeIfNeeded({int activeTabIndex = 2}) async {
    _lastActiveTab = activeTabIndex;
    if (state.accountKey.trim().isEmpty) return;
    if (_initialized) {
      await loadTabIfNeeded(activeTabIndex);
      return;
    }
    _initialized = true;
    await Future.wait([
      _fetchSettings(force: false),
      _fetchProfile(force: false),
      loadTabIfNeeded(activeTabIndex),
    ]);
  }

  Future<void> loadTabIfNeeded(int tabIndex, {bool force = false}) async {
    _lastActiveTab = tabIndex;
    if (state.accountKey.trim().isEmpty) return;
    switch (tabIndex) {
      case 0:
        await Future.wait([
          _fetchGstInvoices(force: force),
          _fetchBillingInvoices(force: force),
          _fetchEwayBills(force: force),
        ]);
        break;
      case 1:
        await Future.wait([
          _fetchReconciliations(force: force),
          _fetchSuppliers(force: false),
        ]);
        break;
      case 2:
        await _fetchGstr3b(force: force);
        break;
      case 3:
        await _fetchGstr9(fy: state.selectedFy, force: force);
        break;
    }
  }

  Future<void> selectFinancialYear(String fy) async {
    final normalized = fy.replaceAll('FY ', '').replaceAll('–', '-').trim();
    state = state.copyWith(selectedFy: normalized);
    await _fetchGstr9(fy: normalized, force: true);
  }

  Future<void> ensureInvoiceFormDependencies() async {
    await Future.wait([
      _fetchCustomers(force: false),
      _fetchInventory(force: false),
    ]);
  }

  Future<void> refreshAll({int? activeTabIndex}) async {
    final tab = activeTabIndex ?? _lastActiveTab;
    await Future.wait([
      _fetchSettings(force: true),
      _fetchProfile(force: true),
      loadTabIfNeeded(tab, force: true),
    ]);
  }

  Future<void> _fetchSettings({required bool force}) async {
    if (state.settings.isLoading) return;
    if (!force && state.settings.isLoaded && !state.settings.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      settings: state.settings.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getGstSettings(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        settings: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        settings: state.settings.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchProfile({required bool force}) async {
    if (state.profile.isLoading) return;
    if (!force && state.profile.isLoaded && !state.profile.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      profile: state.profile.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getBusinessProfile(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        profile: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        profile: state.profile.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchGstInvoices({required bool force}) async {
    if (state.invoices.isLoading) return;
    if (!force && state.invoices.isLoaded && !state.invoices.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      invoices: state.invoices.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getGstInvoices(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        invoices: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        invoices: state.invoices.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchBillingInvoices({required bool force}) async {
    if (state.billingInvoices.isLoading) return;
    if (!force && state.billingInvoices.isLoaded && !state.billingInvoices.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      billingInvoices:
          state.billingInvoices.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getBillingInvoices(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        billingInvoices: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        billingInvoices:
            state.billingInvoices.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchReconciliations({required bool force}) async {
    if (state.reconciliations.isLoading) return;
    if (!force && state.reconciliations.isLoaded && !state.reconciliations.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      reconciliations:
          state.reconciliations.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getReconciliations(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        reconciliations: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        reconciliations:
            state.reconciliations.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchGstr3b({required bool force}) async {
    if (state.gstr3b.isLoading) return;
    if (!force && state.gstr3b.isLoaded && !state.gstr3b.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      gstr3b: state.gstr3b.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getGstr3b(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        gstr3b: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        gstr3b: state.gstr3b.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchGstr9({required String fy, required bool force}) async {
    if (state.gstr9.isLoading) return;
    if (!force &&
        state.gstr9.isLoaded &&
        state.gstr9.data.financialYear == fy &&
        !state.gstr9.isStale()) {
      return;
    }
    final gen = state.generation;
    state = state.copyWith(
      gstr9: state.gstr9.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getGstr9(
        fy: fy,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        gstr9: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        gstr9: state.gstr9.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchEwayBills({required bool force}) async {
    if (state.eways.isLoading) return;
    if (!force && state.eways.isLoaded && !state.eways.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      eways: state.eways.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getEwayBills(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        eways: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        eways: state.eways.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchCustomers({required bool force}) async {
    if (state.customers.isLoading) return;
    if (!force && state.customers.isLoaded && !state.customers.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      customers: state.customers.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getCustomers(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        customers: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        customers: state.customers.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchInventory({required bool force}) async {
    if (state.inventory.isLoading) return;
    if (!force && state.inventory.isLoaded && !state.inventory.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      inventory: state.inventory.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getInventory(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        inventory: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        inventory: state.inventory.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  Future<void> _fetchSuppliers({required bool force}) async {
    if (state.suppliers.isLoading) return;
    if (!force && state.suppliers.isLoaded && !state.suppliers.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      suppliers: state.suppliers.copyWith(status: GstLoadStatus.loading, clearError: true),
    );
    try {
      final result = await _repo.getSuppliers(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        suppliers: GstResourceState(
          data: result,
          status: GstLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is GstApiException ? e.message : e.toString();
      state = state.copyWith(
        suppliers: state.suppliers.copyWith(status: GstLoadStatus.error, error: msg),
      );
    }
  }

  // ── Mutations ──

  Future<GstInvoiceModel> createGstInvoice(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await _repo.createGstInvoice(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return created;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchGstInvoices(force: true),
        _fetchGstr3b(force: true),
      ]);
      return created;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deleteGstInvoice(String invoiceId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.deleteGstInvoice(
        invoiceId: invoiceId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchGstInvoices(force: true),
        _fetchGstr3b(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> runReconciliation([Map<String, dynamic>? payload]) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.runReconciliation(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchReconciliations(force: true),
        _fetchGstr3b(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<GstEwayBillModel> generateEwayBill(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await _repo.generateEwayBill(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return created;
      state = state.copyWith(isSubmitting: false);
      await _fetchEwayBills(force: true);
      return created;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<GstCustomerModel> quickAddCustomer(Map<String, dynamic> payload) async {
    final created = await _repo.quickAddCustomer(
      payload: payload,
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
    if (mounted) {
      await _fetchCustomers(force: true);
    }
    return created;
  }
}

final gstRepositoryProvider = Provider<GstRepository>((ref) {
  return GstRepository();
});

final gstStateProvider =
    StateNotifierProvider<GstStateNotifier, GstState>((ref) {
  final repo = ref.watch(gstRepositoryProvider);
  final account = ref.read(activeAccountProvider);
  final branchScope = ref.read(selectedShowroomScopeProvider);
  final notifier = GstStateNotifier(
    repo,
    accountKey: account.email.trim().toLowerCase(),
    branchScope: branchScope,
  );
  ref.listen<AccountModel>(activeAccountProvider, (_, next) {
    notifier.syncContext(
      accountKey: next.email,
      branchScope: ref.read(selectedShowroomScopeProvider),
    );
  });
  ref.listen<String>(selectedShowroomScopeProvider, (_, next) {
    notifier.syncContext(
      accountKey: ref.read(activeAccountProvider).email,
      branchScope: next,
    );
  });
  return notifier;
});

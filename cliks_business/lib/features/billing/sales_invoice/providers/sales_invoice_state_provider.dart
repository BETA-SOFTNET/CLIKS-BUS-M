import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/providers/subscription_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/sales_invoice_models.dart';
import '../repositories/sales_invoice_repository.dart';
import '../services/sales_invoice_api_service.dart';

final salesInvoiceApiServiceProvider = Provider<SalesInvoiceApiService>((ref) {
  return SalesInvoiceApiService();
});

final salesInvoiceRepositoryProvider = Provider<SalesInvoiceRepository>((ref) {
  return SalesInvoiceRepository(api: ref.watch(salesInvoiceApiServiceProvider));
});

final deliveryDriversProvider = FutureProvider.autoDispose
    .family<List<DeliveryDriver>, SubscriptionScope>(
      (ref, scope) => ref
          .watch(salesInvoiceRepositoryProvider)
          .fetchDeliveryDrivers(accountEmail: scope.$1, branchId: scope.$2),
    );

@immutable
class SalesInvoiceState {
  final String accountKey;
  final String? branchId;
  final List<SalesInvoiceModel> invoices;
  final int totalInvoiceMetaCount;
  final List<SalesReturnModel> salesReturns;
  final List<SalesReturnModel> warrantyClaims;
  final Map<String, List<InvoicePaymentModel>> paymentsByInvoice;
  final List<DeliveryChallanModel> createdChallans;
  final List<EInvoiceRecordModel> createdEInvoices;
  final List<EWayBillRecordModel> createdEWayBills;
  final List<SalesInvoiceCustomerModel> customers;
  final List<SalesInvoiceProductModel> products;
  final BusinessProfileSummary? businessProfile;
  final SalesInvoiceModel? editingInvoice;
  final String activeTemplateId;

  final bool isLoadingInvoices;
  final bool isLoadingReturns;
  final bool isLoadingWarrantyClaims;
  final bool isLoadingChallans;
  final bool isLoadingCatalogs;
  final bool isSubmitting;
  final Set<String> busyInvoiceIds;
  final Set<String> loadingPaymentsIds;

  final String? invoicesError;
  final String? returnsError;
  final String? warrantyClaimsError;
  final String? challansError;
  final String? catalogsError;

  final String searchQuery;
  final DateTime? filterDate;
  final String statusFilter;
  final DateTime? lastInvoicesLoadedAt;
  final DateTime? lastReturnsLoadedAt;
  final DateTime? lastWarrantyClaimsLoadedAt;
  final DateTime? lastChallansLoadedAt;

  const SalesInvoiceState({
    this.accountKey = '',
    this.branchId,
    this.invoices = const [],
    this.totalInvoiceMetaCount = 0,
    this.salesReturns = const [],
    this.warrantyClaims = const [],
    this.paymentsByInvoice = const {},
    this.createdChallans = const [],
    this.createdEInvoices = const [],
    this.createdEWayBills = const [],
    this.customers = const [],
    this.products = const [],
    this.businessProfile,
    this.editingInvoice,
    this.activeTemplateId = 'premium_corporate',
    this.isLoadingInvoices = false,
    this.isLoadingReturns = false,
    this.isLoadingWarrantyClaims = false,
    this.isLoadingChallans = false,
    this.isLoadingCatalogs = false,
    this.isSubmitting = false,
    this.busyInvoiceIds = const {},
    this.loadingPaymentsIds = const {},
    this.invoicesError,
    this.returnsError,
    this.warrantyClaimsError,
    this.challansError,
    this.catalogsError,
    this.searchQuery = '',
    this.filterDate,
    this.statusFilter = 'All Status',
    this.lastInvoicesLoadedAt,
    this.lastReturnsLoadedAt,
    this.lastWarrantyClaimsLoadedAt,
    this.lastChallansLoadedAt,
  });

  SalesInvoiceState copyWith({
    String? accountKey,
    String? branchId,
    bool clearBranchId = false,
    List<SalesInvoiceModel>? invoices,
    int? totalInvoiceMetaCount,
    List<SalesReturnModel>? salesReturns,
    List<SalesReturnModel>? warrantyClaims,
    Map<String, List<InvoicePaymentModel>>? paymentsByInvoice,
    List<DeliveryChallanModel>? createdChallans,
    List<EInvoiceRecordModel>? createdEInvoices,
    List<EWayBillRecordModel>? createdEWayBills,
    List<SalesInvoiceCustomerModel>? customers,
    List<SalesInvoiceProductModel>? products,
    BusinessProfileSummary? businessProfile,
    SalesInvoiceModel? editingInvoice,
    bool clearEditingInvoice = false,
    String? activeTemplateId,
    bool? isLoadingInvoices,
    bool? isLoadingReturns,
    bool? isLoadingWarrantyClaims,
    bool? isLoadingChallans,
    bool? isLoadingCatalogs,
    bool? isSubmitting,
    Set<String>? busyInvoiceIds,
    Set<String>? loadingPaymentsIds,
    String? invoicesError,
    bool clearInvoicesError = false,
    String? returnsError,
    String? warrantyClaimsError,
    bool clearWarrantyClaimsError = false,
    bool clearReturnsError = false,
    String? challansError,
    bool clearChallansError = false,
    String? catalogsError,
    bool clearCatalogsError = false,
    String? searchQuery,
    DateTime? filterDate,
    bool clearFilterDate = false,
    String? statusFilter,
    DateTime? lastInvoicesLoadedAt,
    DateTime? lastReturnsLoadedAt,
    DateTime? lastWarrantyClaimsLoadedAt,
    DateTime? lastChallansLoadedAt,
  }) {
    return SalesInvoiceState(
      accountKey: accountKey ?? this.accountKey,
      branchId: clearBranchId ? null : (branchId ?? this.branchId),
      invoices: invoices ?? this.invoices,
      totalInvoiceMetaCount: totalInvoiceMetaCount ?? this.totalInvoiceMetaCount,
      salesReturns: salesReturns ?? this.salesReturns,
      warrantyClaims: warrantyClaims ?? this.warrantyClaims,
      paymentsByInvoice: paymentsByInvoice ?? this.paymentsByInvoice,
      createdChallans: createdChallans ?? this.createdChallans,
      createdEInvoices: createdEInvoices ?? this.createdEInvoices,
      createdEWayBills: createdEWayBills ?? this.createdEWayBills,
      customers: customers ?? this.customers,
      products: products ?? this.products,
      businessProfile: businessProfile ?? this.businessProfile,
      editingInvoice:
          clearEditingInvoice ? null : (editingInvoice ?? this.editingInvoice),
      activeTemplateId: activeTemplateId ?? this.activeTemplateId,
      isLoadingInvoices: isLoadingInvoices ?? this.isLoadingInvoices,
      isLoadingReturns: isLoadingReturns ?? this.isLoadingReturns,
      isLoadingWarrantyClaims: isLoadingWarrantyClaims ?? this.isLoadingWarrantyClaims,
      isLoadingChallans: isLoadingChallans ?? this.isLoadingChallans,
      isLoadingCatalogs: isLoadingCatalogs ?? this.isLoadingCatalogs,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      busyInvoiceIds: busyInvoiceIds ?? this.busyInvoiceIds,
      loadingPaymentsIds: loadingPaymentsIds ?? this.loadingPaymentsIds,
      invoicesError:
          clearInvoicesError ? null : (invoicesError ?? this.invoicesError),
      returnsError: clearReturnsError ? null : (returnsError ?? this.returnsError),
      warrantyClaimsError: clearWarrantyClaimsError ? null : (warrantyClaimsError ?? this.warrantyClaimsError),
      challansError: clearChallansError ? null : (challansError ?? this.challansError),
      catalogsError:
          clearCatalogsError ? null : (catalogsError ?? this.catalogsError),
      searchQuery: searchQuery ?? this.searchQuery,
      filterDate: clearFilterDate ? null : (filterDate ?? this.filterDate),
      statusFilter: statusFilter ?? this.statusFilter,
      lastInvoicesLoadedAt: lastInvoicesLoadedAt ?? this.lastInvoicesLoadedAt,
      lastReturnsLoadedAt: lastReturnsLoadedAt ?? this.lastReturnsLoadedAt,
      lastWarrantyClaimsLoadedAt: lastWarrantyClaimsLoadedAt ?? this.lastWarrantyClaimsLoadedAt,
      lastChallansLoadedAt: lastChallansLoadedAt ?? this.lastChallansLoadedAt,
    );
  }

  InvoiceDashboardKpis get kpis => InvoiceDashboardKpis.fromInvoices(invoices);

  List<SalesInvoiceModel> get filteredInvoices {
    final q = searchQuery.trim().toLowerCase();
    final st = statusFilter.trim().toLowerCase();

    return invoices.where((inv) {
      if (st.isNotEmpty && st != 'all status' && st != 'all') {
        if (st == 'pos billed') {
          if (!inv.isPos) return false;
        } else if (st == 'paid') {
          if (!inv.isPaid) return false;
        } else if (st == 'partial' || st == 'partially paid') {
          if (!inv.isPartial) return false;
        } else if (st == 'pending' || st == 'unpaid') {
          if (inv.isPaid || inv.isCancelled) return false;
        } else if (inv.normalizedStatus != st) {
          return false;
        }
      }

      if (filterDate != null && inv.invoiceDate != null) {
        final d = filterDate!;
        final invD = inv.invoiceDate!;
        if (d.year != invD.year || d.month != invD.month || d.day != invD.day) {
          return false;
        }
      }

      if (q.isNotEmpty) {
        final inNo = inv.invoiceNumber.toLowerCase().contains(q);
        final inName = inv.customerName.toLowerCase().contains(q);
        final inEmail = inv.customerEmail.toLowerCase().contains(q);
        final inGstin = inv.customerGstin.toLowerCase().contains(q);
        final inId = inv.id.toLowerCase().contains(q);
        if (!inNo && !inName && !inEmail && !inGstin && !inId) return false;
      }

      return true;
    }).toList();
  }

  List<SalesReturnModel> get filteredReturns => _filterReturns(salesReturns);
  List<SalesReturnModel> get filteredWarrantyClaims => _filterReturns(warrantyClaims);

  List<SalesReturnModel> _filterReturns(List<SalesReturnModel> records) {
    final q = searchQuery.trim().toLowerCase();
    final st = statusFilter.trim().toLowerCase();
    return records.where((ret) {
      if (st != 'all status') {
        if (ret.status.trim().toLowerCase() != st) return false;
      }
      if (filterDate != null) {
        final d = filterDate!;
        final retDate = DateTime.tryParse(ret.returnDate.trim())?.toLocal();
        if (retDate == null ||
            (d.year != retDate.year ||
                d.month != retDate.month ||
                d.day != retDate.day)) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final inRef = ret.returnNumber.toLowerCase().contains(q);
        final inClient = ret.customerName.toLowerCase().contains(q);
        final inInv = ret.invoiceNumber.toLowerCase().contains(q);
        final inProduct = ret.productName.toLowerCase().contains(q);
        final inSerial = ret.serialNumber.toLowerCase().contains(q);
        if (!inRef && !inClient && !inInv && !inProduct && !inSerial) return false;
      }
      return true;
    }).toList();
  }

  List<EInvoiceRecordModel> get eInvoices {
    final byKey = <String, EInvoiceRecordModel>{};
    for (final rec in createdEInvoices) {
      final key = rec.irn.isNotEmpty ? rec.irn : rec.invoiceNumber;
      if (key.isNotEmpty) byKey[key] = rec;
    }
    for (final inv in invoices) {
      if (inv.hasEInvoice) {
        final rec = EInvoiceRecordModel(
          invoiceId: inv.id,
          invoiceNumber: inv.invoiceNumber,
          customerName: inv.customerName,
          customerGstin: inv.customerGstin,
          irn: inv.irn ?? '',
          ackNo: inv.ackNo ?? '',
          ackDate: inv.ackDate ?? '',
          qrCode: inv.qrCode ?? '',
          taxableValue: inv.subtotal,
          taxAmount: inv.taxTotal,
          totalAmount: inv.grandTotal,
        );
        final key = rec.irn.isNotEmpty ? rec.irn : rec.invoiceNumber;
        byKey.putIfAbsent(key, () => rec);
      }
    }
    return byKey.values.toList();
  }

  List<EWayBillRecordModel> get allEWayBills {
    final byNo = <String, EWayBillRecordModel>{};
    for (final b in createdEWayBills) {
      if (b.ewayBillNo.isNotEmpty) byNo[b.ewayBillNo] = b;
    }
    for (final inv in invoices) {
      if (inv.ewayBillNo != null && inv.ewayBillNo!.isNotEmpty) {
        byNo.putIfAbsent(
          inv.ewayBillNo!,
          () => EWayBillRecordModel(
            ewayBillNo: inv.ewayBillNo!,
            invoiceId: inv.id,
            invoiceNumber: inv.invoiceNumber,
            carrierName: 'Transporter',
            transporterId: '',
            vehicleNo: '',
            distanceKm: 0,
            transportMode: 'Road',
            validUpto: inv.ewayValidUpto ?? '',
            routeLabel: inv.shippingAddress,
          ),
        );
      }
    }
    return byNo.values.toList();
  }
}

class SalesInvoiceStateNotifier extends StateNotifier<SalesInvoiceState> {
  final Ref _ref;
  final SalesInvoiceRepository _repo;
  int _generation = 0;
  final _returnLoadRevisions = <SalesReturnKind, int>{};

  SalesInvoiceStateNotifier(this._ref, this._repo)
      : super(
          SalesInvoiceState(
            accountKey: _normEmail(_ref.read(activeAccountProvider).email),
            branchId: SalesInvoiceApiService.sanitizeBranchId(
              _ref.read(selectedShowroomScopeProvider),
            ),
          ),
        ) {
    _ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
      final p = _normEmail(prev?.email);
      final n = _normEmail(next.email);
      if (p != n || prev?.id != next.id) {
        _handleContextSwitch(
          accountKey: n,
          branchId: SalesInvoiceApiService.sanitizeBranchId(
            _ref.read(selectedShowroomScopeProvider),
          ),
        );
      }
    });

    _ref.listen<String?>(selectedShowroomScopeProvider, (prev, next) {
      final p = SalesInvoiceApiService.sanitizeBranchId(prev);
      final n = SalesInvoiceApiService.sanitizeBranchId(next);
      if (p != n) {
        _handleContextSwitch(
          accountKey: _normEmail(_ref.read(activeAccountProvider).email),
          branchId: n,
        );
      }
    });

    Future.microtask(() {
      if (mounted) loadInvoices(force: true);
    });
  }

  static String _normEmail(String? email) => (email ?? '').trim().toLowerCase();

  void _handleContextSwitch({
    required String accountKey,
    required String? branchId,
  }) {
    if (!mounted) return;
    _generation++;
    state = SalesInvoiceState(
      accountKey: accountKey,
      branchId: branchId,
      isLoadingInvoices: true,
    );
    loadInvoices(force: true);
  }

  Future<void> loadInvoices({bool force = false, String? serverSearch}) async {
    if (!mounted) return;
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    if (!force &&
        serverSearch == null &&
        state.lastInvoicesLoadedAt != null &&
        !state.isLoadingInvoices) {
      return;
    }

    state = state.copyWith(
      accountKey: accountKey,
      branchId: branchId,
      clearBranchId: branchId == null,
      isLoadingInvoices: true,
      clearInvoicesError: true,
    );

    try {
      final res = await _repo.fetchAllInvoices(
        accountEmail: accountKey,
        branchId: branchId,
        search: serverSearch,
      );
      if (!mounted || _generation != gen) return;

      state = state.copyWith(
        invoices: res.invoices,
        totalInvoiceMetaCount: res.total,
        isLoadingInvoices: false,
        lastInvoicesLoadedAt: DateTime.now(),
        clearInvoicesError: true,
      );
    } on SalesInvoiceApiException catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoadingInvoices: false,
        invoicesError: e.message,
      );
    } catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoadingInvoices: false,
        invoicesError: 'Unable to load invoices: $e',
      );
    }
  }

  Future<void> loadSalesReturns({
    bool force = false,
    SalesReturnKind kind = SalesReturnKind.sales,
  }) async {
    if (!mounted) return;
    final warranty = kind == SalesReturnKind.warranty;
    final loading = warranty ? state.isLoadingWarrantyClaims : state.isLoadingReturns;
    final lastLoaded = warranty ? state.lastWarrantyClaimsLoadedAt : state.lastReturnsLoadedAt;
    if (loading || (!force && lastLoaded != null)) return;

    final generation = _generation;
    final revision = _returnLoadRevisions.update(kind, (value) => value + 1, ifAbsent: () => 1);
    final account = state.accountKey;
    final branch = state.branchId;
    bool isCurrent() => mounted && generation == _generation &&
        revision == _returnLoadRevisions[kind];

    state = warranty
        ? state.copyWith(isLoadingWarrantyClaims: true, clearWarrantyClaimsError: true)
        : state.copyWith(isLoadingReturns: true, clearReturnsError: true);
    try {
      final records = await _repo.fetchSalesReturns(
        kind: kind, accountEmail: account, branchId: branch,
      );
      if (!isCurrent()) return;
      state = warranty
          ? state.copyWith(warrantyClaims: records, isLoadingWarrantyClaims: false,
              lastWarrantyClaimsLoadedAt: DateTime.now())
          : state.copyWith(salesReturns: records, isLoadingReturns: false,
              lastReturnsLoadedAt: DateTime.now());
    } catch (error) {
      if (!isCurrent()) return;
      final message = error is SalesInvoiceApiException ? error.message
          : warranty ? 'Could not load warranty claims.' : 'Could not load sales returns.';
      state = warranty
          ? state.copyWith(isLoadingWarrantyClaims: false, warrantyClaimsError: message)
          : state.copyWith(isLoadingReturns: false, returnsError: message);
    }
  }

  Future<void> ensureCatalogsLoaded({bool force = false}) async {
    if (!mounted) return;
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
    if (!force &&
        state.accountKey == accountKey &&
        state.branchId == branchId &&
        state.customers.isNotEmpty &&
        state.products.isNotEmpty &&
        state.businessProfile != null) {
      return;
    }

    state = state.copyWith(
      accountKey: accountKey,
      branchId: branchId,
      clearBranchId: branchId == null,
      isLoadingCatalogs: true,
      clearCatalogsError: true,
    );
    var customers = state.customers;
    var products = state.products;
    var profile = state.businessProfile;
    String? err;

    try {
      customers = await _repo.fetchCustomers(
        accountEmail: accountKey,
        branchId: branchId,
      );
    } catch (e) {
      err = e.toString();
    }
    if (!mounted || _generation != gen) return;

    try {
      products = await _repo.fetchProducts(
        accountEmail: accountKey,
        branchId: branchId,
      );
    } catch (e) {
      err ??= e.toString();
    }
    if (!mounted || _generation != gen) return;

    var activeTemplate = state.activeTemplateId;
    try {
      profile = await _repo.fetchBusinessProfile(
        accountEmail: accountKey,
        branchId: branchId,
      );
    } catch (_) {}
    if (!mounted || _generation != gen) return;

    try {
      final serverTemplate = await _repo.fetchActiveInvoiceTemplate(
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (serverTemplate != null && serverTemplate.isNotEmpty) {
        activeTemplate = serverTemplate;
      }
    } catch (_) {}
    if (!mounted || _generation != gen) return;

    state = state.copyWith(
      customers: customers,
      products: products,
      businessProfile: profile,
      activeTemplateId: activeTemplate,
      isLoadingCatalogs: false,
      catalogsError: err,
      clearCatalogsError: err == null,
    );
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadInvoices(force: true),
      loadSalesReturns(force: true),
      ensureCatalogsLoaded(force: true),
    ]);
  }

  Future<void> setActiveTemplate(String templateId) async {
    final gen = _generation;
    state = state.copyWith(activeTemplateId: templateId);
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
    try {
      await _repo.saveActiveInvoiceTemplate(
        templateId: templateId,
        accountEmail: accountKey,
        branchId: branchId,
      );
    } catch (_) {
      if (!mounted || _generation != gen) return;
    }
  }

  Future<String> fetchNextInvoiceNumber() async {
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
    final prefix = await _repo.fetchInvoicePrefix(
      accountEmail: accountKey,
      branchId: branchId,
    );
    return _repo.fetchNextInvoiceNumber(
      prefix: prefix ?? 'INV',
      accountEmail: accountKey,
      branchId: branchId,
    );
  }

  void setEditingInvoice(SalesInvoiceModel? invoice) {
    state = state.copyWith(
      editingInvoice: invoice,
      clearEditingInvoice: invoice == null,
    );
  }

  Future<void> checkInvoiceQuota([BusinessQuota quota = BusinessQuota.salesInvoices]) {
    final account = _ref.read(currentSubscriptionScopeProvider).$1;
    return _ref.read(subscriptionAccessProvider).checkQuota(
      quota,
      count: (limits) => _countInvoiceUsage(account, limits, quota),
    );
  }

  Future<T> createWithinSalesQuota<T>(Future<T> Function() submit) {
    final account = _ref.read(currentSubscriptionScopeProvider).$1;
    return _ref.read(subscriptionAccessProvider).create(
      BusinessQuota.salesInvoices,
      (limits) => _countInvoiceUsage(account, limits, BusinessQuota.salesInvoices),
      submit,
    );
  }

  Future<int> _countInvoiceUsage(
    String account,
    SubscriptionLimits limits,
    BusinessQuota quota,
  ) async {
    const pageSize = 100;
    final start = limits.usageYearStart(DateTime.now());
    final seen = <String>{};
    var used = 0;
    for (var page = 1; ; page++) {
      final result = await _repo.fetchInvoicesPage(
        accountEmail: account,
        branchId: allShowroomsForSubscriptionUsage,
        page: page,
        limit: pageSize,
      );
      var newRecords = 0;
      for (final invoice in result.invoices) {
        final id = invoice.id.isEmpty ? invoice.invoiceNumber : invoice.id;
        if (!seen.add(id)) continue;
        newRecords++;
        final DateTime? date;
        switch (quota) {
          case BusinessQuota.eInvoices:
            if (!invoice.hasEInvoice) continue;
            date = DateTime.tryParse(invoice.ackDate ?? '') ?? invoice.invoiceDate;
          case BusinessQuota.eWayBills:
            if (invoice.ewayBillNo?.isNotEmpty != true) continue;
            date = DateTime.tryParse(invoice.ewayValidUpto ?? '') ?? invoice.invoiceDate;
          default:
            date = invoice.createdAt ?? invoice.invoiceDate;
        }
        if (date == null || !date.isBefore(start)) used++;
      }
      if (used >= limits.limit(quota) ||
          (result.hasExplicitTotal && seen.length >= result.total) ||
          (!result.hasExplicitTotal && result.invoices.length < pageSize)) {
        return used;
      }
      if (newRecords == 0) {
        throw const SubscriptionLimitException(
          'Could not verify all invoice records. Try again.',
          showUpgrade: false,
        );
      }
    }
  }

  Future<SalesInvoiceModel> createInvoice(SalesInvoiceModel draft) async {
    if (state.isSubmitting) {
      throw const SalesInvoiceApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_SUBMIT',
        message: 'Invoice submission is already in progress.',
      );
    }
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(isSubmitting: true, clearInvoicesError: true);
    try {
      final created = await createWithinSalesQuota(
        () => _repo.createInvoice(
        invoice: draft,
        accountEmail: accountKey,
        branchId: branchId,
      ),
      );
      if (!mounted || _generation != gen) return created;
      state = state.copyWith(isSubmitting: false, clearEditingInvoice: true);
      await loadInvoices(force: true);
      return created;
    } catch (e) {
      if (mounted && _generation == gen) {
        state = state.copyWith(isSubmitting: false);
      }
      rethrow;
    }
  }

  Future<SalesInvoiceModel> updateInvoice(SalesInvoiceModel updated) async {
    if (state.isSubmitting) {
      throw const SalesInvoiceApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_SUBMIT',
        message: 'Invoice update is already in progress.',
      );
    }
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(isSubmitting: true, clearInvoicesError: true);
    try {
      final saved = await _repo.updateInvoice(
        invoice: updated,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return saved;
      state = state.copyWith(isSubmitting: false, clearEditingInvoice: true);
      await loadInvoices(force: true);
      return saved;
    } catch (e) {
      if (mounted && _generation == gen) {
        state = state.copyWith(isSubmitting: false);
      }
      rethrow;
    }
  }

  Future<void> deleteInvoice(String invoiceId) async {
    if (state.busyInvoiceIds.contains(invoiceId)) return;
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(busyInvoiceIds: {...state.busyInvoiceIds, invoiceId});
    try {
      await _repo.deleteInvoice(
        invoiceId: invoiceId,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return;
      final remaining = state.invoices.where((i) => i.id != invoiceId).toList();
      final nextBusy = Set<String>.from(state.busyInvoiceIds)..remove(invoiceId);
      state = state.copyWith(invoices: remaining, busyInvoiceIds: nextBusy);
    } catch (e) {
      if (mounted && _generation == gen) {
        final nextBusy = Set<String>.from(state.busyInvoiceIds)..remove(invoiceId);
        state = state.copyWith(busyInvoiceIds: nextBusy);
      }
      rethrow;
    }
  }

  Future<List<InvoicePaymentModel>> loadPaymentsForInvoice(String invoiceId) async {
    if (!mounted) return const [];
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(
      loadingPaymentsIds: {...state.loadingPaymentsIds, invoiceId},
    );
    try {
      final payments = await _repo.fetchInvoicePayments(
        invoiceId: invoiceId,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return payments;
      final nextLoading = Set<String>.from(state.loadingPaymentsIds)
        ..remove(invoiceId);
      final nextMap = Map<String, List<InvoicePaymentModel>>.from(
        state.paymentsByInvoice,
      )..[invoiceId] = payments;
      state = state.copyWith(
        paymentsByInvoice: nextMap,
        loadingPaymentsIds: nextLoading,
      );
      return payments;
    } catch (e) {
      if (mounted && _generation == gen) {
        final nextLoading = Set<String>.from(state.loadingPaymentsIds)
          ..remove(invoiceId);
        state = state.copyWith(loadingPaymentsIds: nextLoading);
      }
      rethrow;
    }
  }

  Future<void> addInvoicePayment({
    required SalesInvoiceModel invoice,
    required double amount,
    required String paymentMode,
    required String paymentDate,
    String? referenceNo,
    String? notes,
  }) async {
    if (invoice.isCancelled) {
      throw const SalesInvoiceApiException(
        statusCode: 400,
        errorCode: 'CANCELLED_INVOICE',
        message: 'Cannot record payment against a cancelled invoice.',
      );
    }
    if (amount <= 0) {
      throw const SalesInvoiceApiException(
        statusCode: 400,
        errorCode: 'INVALID_AMOUNT',
        message: 'Payment amount must be greater than zero.',
      );
    }
    if (state.busyInvoiceIds.contains(invoice.id)) {
      throw const SalesInvoiceApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_PAYMENT',
        message: 'A payment submission for this invoice is already in progress.',
      );
    }

    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(busyInvoiceIds: {...state.busyInvoiceIds, invoice.id});
    try {
      await _repo.addInvoicePayment(
        invoiceId: invoice.id,
        amount: amount,
        paymentMode: paymentMode,
        paymentDate: paymentDate,
        referenceNo: referenceNo,
        notes: notes,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return;
      final nextBusy = Set<String>.from(state.busyInvoiceIds)..remove(invoice.id);
      state = state.copyWith(busyInvoiceIds: nextBusy);

      await loadPaymentsForInvoice(invoice.id);
      await loadInvoices(force: true);
    } catch (e) {
      if (mounted && _generation == gen) {
        final nextBusy = Set<String>.from(state.busyInvoiceIds)..remove(invoice.id);
        state = state.copyWith(busyInvoiceIds: nextBusy);
      }
      rethrow;
    }
  }

  Future<SalesReturnModel> createSalesReturn({
    SalesReturnKind kind = SalesReturnKind.sales,
    required String invoiceId,
    String invoiceNumber = '',
    required String customerId,
    required String customerName,
    required String returnDate,
    required String reason,
    required double totalAmount,
    required List<SalesReturnItemModel> items,
  }) async {
    if (state.isSubmitting) {
      throw const SalesInvoiceApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_SUBMIT',
        message: 'Sales return submission is already in progress.',
      );
    }
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(isSubmitting: true);
    try {
      final warranty = kind == SalesReturnKind.warranty;
      await _ref.read(subscriptionAccessProvider).requireTier(
        BusinessTier.micro, warranty ? 'Warranty claims' : 'Sales returns',
      );
      if (!mounted || _generation != gen) {
        throw StateError('The active account or branch changed. Reopen the form.');
      }
      final created = await _repo.createSalesReturn(
        kind: kind,
        invoiceId: invoiceId,
        invoiceNumber: invoiceNumber,
        customerId: customerId,
        customerName: customerName,
        returnDate: returnDate,
        reason: reason,
        totalAmount: totalAmount,
        items: items,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return created;
      _returnLoadRevisions.update(kind, (value) => value + 1, ifAbsent: () => 1);
      final previous = warranty ? state.warrantyClaims : state.salesReturns;
      final records = [created, ...previous.where((record) => record.id != created.id)];
      state = warranty
          ? state.copyWith(warrantyClaims: records, isSubmitting: false,
              isLoadingWarrantyClaims: false, clearWarrantyClaimsError: true)
          : state.copyWith(salesReturns: records, isSubmitting: false,
              isLoadingReturns: false, clearReturnsError: true);
      if (!warranty) await loadInvoices(force: true);
      return created;
    } catch (e) {
      if (mounted && _generation == gen) {
        state = state.copyWith(isSubmitting: false);
      }
      rethrow;
    }
  }

  Future<EInvoiceRecordModel> generateEInvoice(SalesInvoiceModel invoice) async {
    if (invoice.hasEInvoice) {
      throw const SalesInvoiceApiException(
        statusCode: 400,
        errorCode: 'DUPLICATE_IRN',
        message: 'e-Invoice IRN is already generated for this invoice.',
      );
    }
    if (state.busyInvoiceIds.contains('irn:${invoice.id}')) {
      throw const SalesInvoiceApiException(
        statusCode: 409,
        errorCode: 'IN_FLIGHT_IRN',
        message: 'e-Invoice generation is already in progress.',
      );
    }

    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
    final lockKey = 'irn:${invoice.id}';

    state = state.copyWith(busyInvoiceIds: {...state.busyInvoiceIds, lockKey});
    try {
      final rec = await _ref.read(subscriptionAccessProvider).create(
        BusinessQuota.eInvoices,
        (limits) => _countInvoiceUsage(accountKey, limits, BusinessQuota.eInvoices),
        () => _repo.generateEInvoice(
        invoice: invoice,
        accountEmail: accountKey,
        branchId: branchId,
      ),
      );
      if (!mounted || _generation != gen) return rec;
      final nextBusy = Set<String>.from(state.busyInvoiceIds)..remove(lockKey);
      final updatedList = state.invoices.map((inv) {
        if (inv.id == invoice.id) {
          return inv.copyWith(
            irn: rec.irn,
            ackNo: rec.ackNo,
            ackDate: rec.ackDate,
            qrCode: rec.qrCode,
          );
        }
        return inv;
      }).toList();
      state = state.copyWith(
        invoices: updatedList,
        createdEInvoices: [
          rec,
          ...state.createdEInvoices.where((e) => e.invoiceId != rec.invoiceId),
        ],
        busyInvoiceIds: nextBusy,
      );
      return rec;
    } catch (e) {
      if (mounted && _generation == gen) {
        final nextBusy = Set<String>.from(state.busyInvoiceIds)..remove(lockKey);
        state = state.copyWith(busyInvoiceIds: nextBusy);
      }
      rethrow;
    }
  }

  Future<EWayBillRecordModel> generateEWayBill({
    required SalesInvoiceModel invoice,
    required String transporterId,
    required String carrierName,
    required String vehicleNo,
    required double distanceKm,
    required String transportMode,
    required String routeLabel,
  }) async {
    final lockKey = 'ewb:${invoice.id}';
    if (state.busyInvoiceIds.contains(lockKey)) {
      throw const SalesInvoiceApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_EWAY_BILL',
        message: 'E-Way Bill generation is already in progress for this invoice.',
      );
    }

    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(busyInvoiceIds: {...state.busyInvoiceIds, lockKey});
    try {
      final created = await _ref.read(subscriptionAccessProvider).create(
        BusinessQuota.eWayBills,
        (limits) => _countInvoiceUsage(accountKey, limits, BusinessQuota.eWayBills),
        () => _repo.generateEWayBill(
        invoice: invoice,
        transporterId: transporterId,
        carrierName: carrierName,
        vehicleNo: vehicleNo,
        distanceKm: distanceKm,
        transportMode: transportMode,
        routeLabel: routeLabel,
        accountEmail: accountKey,
        branchId: branchId,
      ),
      );
      if (!mounted || _generation != gen) return created;
      final nextBusy = Set<String>.from(state.busyInvoiceIds)..remove(lockKey);
      state = state.copyWith(
        createdEWayBills: [created, ...state.createdEWayBills],
        busyInvoiceIds: nextBusy,
      );
      return created;
    } catch (e) {
      if (mounted && _generation == gen) {
        final nextBusy = Set<String>.from(state.busyInvoiceIds)..remove(lockKey);
        state = state.copyWith(busyInvoiceIds: nextBusy);
      }
      rethrow;
    }
  }

  Future<DeliveryChallanModel> createDeliveryChallan({
    required String challanNo,
    required String customerId,
    required String customerName,
    String? invoiceNumber,
    required String challanDate,
    required String vehicleNo,
    required List<Map<String, dynamic>> items,
  }) async {
    if (state.isSubmitting) {
      throw const SalesInvoiceApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_CHALLAN',
        message: 'Delivery challan creation is already in progress.',
      );
    }
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(isSubmitting: true);
    try {
      await _ref.read(subscriptionAccessProvider).requireTier(BusinessTier.micro, 'Delivery challans');
      final created = await _repo.createDeliveryChallan(
        challanNo: challanNo,
        customerId: customerId,
        customerName: customerName,
        invoiceNumber: invoiceNumber,
        challanDate: challanDate,
        vehicleNo: vehicleNo,
        items: items,
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return created;
      state = state.copyWith(
        createdChallans: [created, ...state.createdChallans],
        isSubmitting: false,
      );
      return created;
    } catch (e) {
      if (mounted && _generation == gen) {
        state = state.copyWith(isSubmitting: false);
      }
      rethrow;
    }
  }

  Future<void> loadDeliveryChallans({bool force = false}) async {
    if (!mounted) return;
    final gen = _generation;
    if (!force && state.lastChallansLoadedAt != null && !state.isLoadingChallans) {
      return;
    }
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(isLoadingChallans: true, clearChallansError: true);
    try {
      final list = await _repo.fetchDeliveryChallans(
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        createdChallans: list,
        isLoadingChallans: false,
        lastChallansLoadedAt: DateTime.now(),
        clearChallansError: true,
      );
    } on SalesInvoiceApiException catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(isLoadingChallans: false, challansError: e.message);
    } catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoadingChallans: false,
        challansError: 'Unable to load delivery challans: $e',
      );
    }
  }

  Future<DeliveryChallanModel> confirmDeliveryChallan({
    required String challanId,
    required String otpCode,
  }) async {
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = SalesInvoiceApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    final updated = await _repo.confirmDeliveryChallan(
      challanId: challanId,
      otpCode: otpCode,
      accountEmail: accountKey,
      branchId: branchId,
    );
    if (!mounted || _generation != gen) return updated;

    final nextList = state.createdChallans.map((c) {
      if (c.id == challanId) {
        return updated.id.isNotEmpty
            ? updated
            : c.copyWith(
                isVerified: true,
                deliveryStatus: 'Delivered',
                dispatchStatus: 'delivered',
                status: 'DELIVERED',
              );
      }
      return c;
    }).toList();

    state = state.copyWith(createdChallans: nextList);
    return updated;
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setFilterDate(DateTime? date) {
    state = state.copyWith(
      filterDate: date,
      clearFilterDate: date == null,
    );
  }

  void setStatusFilter(String status) {
    state = state.copyWith(statusFilter: status);
  }

  void clearFilters() {
    state = state.copyWith(
      searchQuery: '',
      clearFilterDate: true,
      statusFilter: 'All Status',
    );
  }
}

final salesInvoiceStateProvider =
    StateNotifierProvider<SalesInvoiceStateNotifier, SalesInvoiceState>((ref) {
  return SalesInvoiceStateNotifier(ref, ref.watch(salesInvoiceRepositoryProvider));
});

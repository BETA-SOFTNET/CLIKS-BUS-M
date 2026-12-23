import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/providers/subscription_provider.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/customer_models.dart';
import '../repositories/customer_repository.dart';
import '../services/customer_api_service.dart';

final customerApiServiceProvider = Provider<CustomerApiService>((ref) {
  return CustomerApiService();
});

final customersRepositoryProvider = Provider<CustomerRepository>((ref) {
  return CustomerRepository(api: ref.watch(customerApiServiceProvider));
});

@immutable
class CustomersState {
  final String accountKey;
  final String? branchId;

  final List<CustomerModel> customers;
  final List<CustomerInvoiceSummaryModel> invoices;
  final Map<String, CustomerLedgerModel> ledgersByCustomer;

  final bool isLoadingCustomers;
  final bool isLoadingReports;
  final bool isSubmitting;
  final Set<String> loadingLedgerIds;
  final Set<String> busyCustomerIds;

  final String? customersError;
  final String? reportsError;
  final Map<String, String> ledgerErrors;

  final String searchQuery;
  final String selectedTypeFilter;
  final String selectedBalanceFilter;

  const CustomersState({
    this.accountKey = '',
    this.branchId,
    this.customers = const [],
    this.invoices = const [],
    this.ledgersByCustomer = const {},
    this.isLoadingCustomers = false,
    this.isLoadingReports = false,
    this.isSubmitting = false,
    this.loadingLedgerIds = const {},
    this.busyCustomerIds = const {},
    this.customersError,
    this.reportsError,
    this.ledgerErrors = const {},
    this.searchQuery = '',
    this.selectedTypeFilter = 'All Types',
    this.selectedBalanceFilter = 'All Balances',
  });

  int get activeCustomersCount =>
      customers.where((c) => c.isActiveStatus).length;

  double get totalOutstanding =>
      customers.fold<double>(0.0, (sum, c) => sum + c.outstanding);

  double get totalAdvance =>
      customers.fold<double>(0.0, (sum, c) => sum + c.advance);

  List<String> get availableTypes {
    final types = <String>{'All Types'};
    for (final c in customers) {
      final t = c.customerType.trim();
      if (t.isNotEmpty) types.add(t);
    }
    return types.toList();
  }

  List<CustomerModel> get filteredCustomers {
    final q = searchQuery.trim().toLowerCase();
    final tFilter = selectedTypeFilter.trim().toLowerCase();
    final bFilter = selectedBalanceFilter.trim().toLowerCase();

    return customers.where((c) {
      if (q.isNotEmpty) {
        final match = c.name.toLowerCase().contains(q) ||
            c.businessName.toLowerCase().contains(q) ||
            (c.phone ?? '').toLowerCase().contains(q) ||
            c.email.toLowerCase().contains(q) ||
            c.gstin.toLowerCase().contains(q) ||
            (c.code ?? '').toLowerCase().contains(q);
        if (!match) return false;
      }

      if (tFilter.isNotEmpty && tFilter != 'all types') {
        if (c.customerType.trim().toLowerCase() != tFilter) return false;
      }

      if (bFilter == 'has outstanding' ||
          bFilter == 'due' ||
          bFilter == 'receivables only') {
        if (c.outstanding <= 0) return false;
      } else if (bFilter == 'advance' || bFilter == 'has advance') {
        if (c.advance <= 0) return false;
      } else if (bFilter == 'settled' ||
          bFilter == 'zero balance' ||
          bFilter == 'settled (₹0)') {
        if (c.outstanding > 0 || c.advance > 0) return false;
      } else if (bFilter == 'high credit limit') {
        if (c.creditLimit < 50000) return false;
      }

      return true;
    }).toList();
  }

  CustomerAgingReportModel computeAgingReport([DateTime? referenceNow]) {
    final now = referenceNow ?? DateTime.now();
    var b0To15 = 0.0;
    var b16To30 = 0.0;
    var b31Plus = 0.0;
    var totalInv = 0.0;
    var totalPaid = 0.0;

    final salesByCustomerId = <String, double>{};
    final salesNameById = <String, String>{};

    for (final inv in invoices) {
      totalInv += inv.totalAmount;
      totalPaid += inv.paidAmount;

      if (inv.customerId.isNotEmpty) {
        salesByCustomerId[inv.customerId] =
            (salesByCustomerId[inv.customerId] ?? 0.0) + inv.totalAmount;
        if (inv.customerName.isNotEmpty) {
          salesNameById[inv.customerId] = inv.customerName;
        }
      }

      if (inv.dueAmount > 0) {
        final anchor = inv.dueDate ?? inv.date ?? now;
        final days = now.difference(anchor).inDays;
        if (days <= 15) {
          b0To15 += inv.dueAmount;
        } else if (days <= 30) {
          b16To30 += inv.dueAmount;
        } else {
          b31Plus += inv.dueAmount;
        }
      }
    }

    // Fallback when /billing/invoices has no records yet, using customer summary totals
    if (invoices.isEmpty) {
      for (final c in customers) {
        totalInv += c.totalInvoiced;
        totalPaid += c.totalPaid;
        if (c.outstanding > 0) {
          b0To15 += c.outstanding;
        }
        if (c.totalInvoiced > 0) {
          salesByCustomerId[c.id] = c.totalInvoiced;
          salesNameById[c.id] = c.name;
        }
      }
    } else {
      for (final c in customers) {
        if (!salesByCustomerId.containsKey(c.id) && c.totalInvoiced > 0) {
          salesByCustomerId[c.id] = c.totalInvoiced;
          salesNameById[c.id] = c.name;
        } else if (salesByCustomerId.containsKey(c.id)) {
          salesNameById[c.id] = c.name;
        }
      }
    }

    final efficiency = totalInv > 0
        ? ((totalPaid / totalInv) * 100.0).clamp(0.0, 100.0)
        : 0.0;

    final overdueCustomers = customers
        .where((c) => c.outstanding > 0)
        .toList()
      ..sort((a, b) => b.outstanding.compareTo(a.outstanding));

    final entries = salesByCustomerId.entries
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final topSales = entries.isNotEmpty ? entries.first.value : 0.0;
    final topContributors = entries.take(6).map((e) {
      return CustomerContributionItem(
        customerId: e.key,
        customerName: salesNameById[e.key] ?? 'Customer #${e.key}',
        totalSales: e.value,
        shareRatio: topSales > 0 ? (e.value / topSales).clamp(0.0, 1.0) : 0.0,
      );
    }).toList();

    return CustomerAgingReportModel(
      bucket0To15: b0To15,
      bucket16To30: b16To30,
      bucket31Plus: b31Plus,
      totalInvoiced: totalInv,
      totalCollected: totalPaid,
      collectionEfficiencyPct: efficiency,
      overdueCustomers: overdueCustomers,
      topContributors: topContributors,
    );
  }

  List<CustomerInvoiceSummaryModel> invoicesForCustomer(CustomerModel customer) {
    return invoices.where((inv) {
      if (inv.customerId.isNotEmpty && customer.id.isNotEmpty) {
        return inv.customerId == customer.id;
      }
      return inv.customerName.trim().toLowerCase() ==
          customer.name.trim().toLowerCase();
    }).toList();
  }

  CustomersState copyWith({
    String? accountKey,
    String? branchId,
    bool clearBranchId = false,
    List<CustomerModel>? customers,
    List<CustomerInvoiceSummaryModel>? invoices,
    Map<String, CustomerLedgerModel>? ledgersByCustomer,
    bool? isLoadingCustomers,
    bool? isLoadingReports,
    bool? isSubmitting,
    Set<String>? loadingLedgerIds,
    Set<String>? busyCustomerIds,
    String? customersError,
    bool clearCustomersError = false,
    String? reportsError,
    bool clearReportsError = false,
    Map<String, String>? ledgerErrors,
    String? searchQuery,
    String? selectedTypeFilter,
    String? selectedBalanceFilter,
  }) {
    return CustomersState(
      accountKey: accountKey ?? this.accountKey,
      branchId: clearBranchId ? null : (branchId ?? this.branchId),
      customers: customers ?? this.customers,
      invoices: invoices ?? this.invoices,
      ledgersByCustomer: ledgersByCustomer ?? this.ledgersByCustomer,
      isLoadingCustomers: isLoadingCustomers ?? this.isLoadingCustomers,
      isLoadingReports: isLoadingReports ?? this.isLoadingReports,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      loadingLedgerIds: loadingLedgerIds ?? this.loadingLedgerIds,
      busyCustomerIds: busyCustomerIds ?? this.busyCustomerIds,
      customersError:
          clearCustomersError ? null : (customersError ?? this.customersError),
      reportsError:
          clearReportsError ? null : (reportsError ?? this.reportsError),
      ledgerErrors: ledgerErrors ?? this.ledgerErrors,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedTypeFilter: selectedTypeFilter ?? this.selectedTypeFilter,
      selectedBalanceFilter:
          selectedBalanceFilter ?? this.selectedBalanceFilter,
    );
  }
}

class CustomersStateNotifier extends StateNotifier<CustomersState> {
  final CustomerRepository _repo;
  final Ref _ref;
  int _generation = 0;

  CustomersStateNotifier(this._repo, this._ref)
      : super(const CustomersState()) {
    _listenToAccountAndBranch();
    _initAndLoad();
  }

  String _currentAccountEmail() {
    return _ref.read(activeAccountProvider).email.trim();
  }

  String? _currentBranchId() {
    return CustomerApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
  }

  void _listenToAccountAndBranch() {
    _ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
      if (prev?.email.trim() != next.email.trim() ||
          prev?.id != next.id) {
        _resetAndReload();
      }
    });

    _ref.listen<String?>(selectedShowroomScopeProvider, (prev, next) {
      if (CustomerApiService.sanitizeBranchId(prev) !=
          CustomerApiService.sanitizeBranchId(next)) {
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
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = CustomersState(
      accountKey: email,
      branchId: branch,
    );
    refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadCustomers(),
      loadReportsData(),
    ]);
  }

  Future<void> loadCustomers() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(
      isLoadingCustomers: true,
      clearCustomersError: true,
    );

    try {
      final results = await Future.wait([
        _repo.fetchAllCustomers(accountEmail: email, branchId: branch),
        _repo.fetchLoyaltyPointsMap(accountEmail: email, branchId: branch),
      ]);
      if (gen != _generation || !mounted) return;

      final list = results[0] as List<CustomerModel>;
      final loyaltyMap = results[1] as Map<String, int>;

      final enriched = list.map((c) {
        final pts = loyaltyMap[c.id];
        if (pts != null && pts != c.loyaltyPoints) {
          return c.copyWith(loyaltyPoints: pts);
        }
        return c;
      }).toList();

      state = state.copyWith(
        customers: enriched,
        isLoadingCustomers: false,
        clearCustomersError: true,
      );
    } catch (e) {
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        isLoadingCustomers: false,
        customersError: _friendlyError(e),
      );
    }
  }

  Future<void> loadReportsData() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(
      isLoadingReports: true,
      clearReportsError: true,
    );

    try {
      final invoices = await _repo.fetchBillingInvoices(
        accountEmail: email,
        branchId: branch,
      );
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        invoices: invoices,
        isLoadingReports: false,
        clearReportsError: true,
      );
    } catch (e) {
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        isLoadingReports: false,
        reportsError: _friendlyError(e),
      );
    }
  }

  Future<CustomerLedgerModel?> loadCustomerLedger(
    String customerId, {
    String? fromDate,
    String? toDate,
  }) async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    final nextLoading = {...state.loadingLedgerIds, customerId};
    final nextErrors = Map<String, String>.from(state.ledgerErrors)
      ..remove(customerId);
    state = state.copyWith(
      loadingLedgerIds: nextLoading,
      ledgerErrors: nextErrors,
    );

    try {
      final ledger = await _repo.fetchCustomerLedger(
        customerId,
        fromDate: fromDate,
        toDate: toDate,
        accountEmail: email,
        branchId: branch,
      );
      if (gen != _generation || !mounted) return null;

      final nextMap = Map<String, CustomerLedgerModel>.from(
        state.ledgersByCustomer,
      )..[customerId] = ledger;

      state = state.copyWith(
        ledgersByCustomer: nextMap,
        loadingLedgerIds: {...state.loadingLedgerIds}..remove(customerId),
      );
      return ledger;
    } catch (e) {
      if (gen != _generation || !mounted) return null;
      final errs = Map<String, String>.from(state.ledgerErrors)
        ..[customerId] = _friendlyError(e);
      state = state.copyWith(
        loadingLedgerIds: {...state.loadingLedgerIds}..remove(customerId),
        ledgerErrors: errs,
      );
      return null;
    }
  }

  Future<CustomerModel> createCustomer(Map<String, dynamic> payload) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(isSubmitting: true);
    try {
      await _ref.read(subscriptionAccessProvider).requireTier(BusinessTier.starter, 'Customer creation');
      final created = await _repo.createCustomer(
        payload,
        accountEmail: email,
        branchId: branch,
      );
      await _syncCustomerToBitTool(created, ownerEmail: email);
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await loadCustomers();
      }
      return created;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
      }
      rethrow;
    }
  }

  Future<void> _syncCustomerToBitTool(
    CustomerModel customer, {
    String? ownerEmail,
  }) async {
    try {
      final rawPhone = (customer.phone ?? '').trim();
      final formattedPhone = rawPhone.isEmpty
          ? ''
          : (rawPhone.startsWith('+') ? rawPhone : '+91 $rawPhone');
      await http
          .post(
            Uri.parse('https://api.bit-tool.com/api/contacts/add'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: json.encode({
              'externalId': customer.id,
              'name': customer.name,
              'phonenumber': formattedPhone,
              'email': customer.email,
              'role': 'customer',
              'userEmail': ownerEmail ?? '',
              'applicationName': 'Cliks Business',
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Non-blocking: primary customer record already persisted in Cliks API
    }
  }

  Future<CustomerModel> updateCustomer(
    String customerId,
    Map<String, dynamic> payload,
  ) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(
      isSubmitting: true,
      busyCustomerIds: {...state.busyCustomerIds, customerId},
    );
    try {
      final updated = await _repo.updateCustomer(
        customerId,
        payload,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(
          isSubmitting: false,
          busyCustomerIds: {...state.busyCustomerIds}..remove(customerId),
        );
        await loadCustomers();
      }
      return updated;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isSubmitting: false,
          busyCustomerIds: {...state.busyCustomerIds}..remove(customerId),
        );
      }
      rethrow;
    }
  }

  Future<void> deleteCustomer(String customerId) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(
      busyCustomerIds: {...state.busyCustomerIds, customerId},
    );
    try {
      await _repo.deleteCustomer(
        customerId,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        final nextCustomers =
            state.customers.where((c) => c.id != customerId).toList();
        state = state.copyWith(
          customers: nextCustomers,
          busyCustomerIds: {...state.busyCustomerIds}..remove(customerId),
        );
        await loadCustomers();
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          busyCustomerIds: {...state.busyCustomerIds}..remove(customerId),
        );
      }
      rethrow;
    }
  }

  Future<void> recordCustomerPayment(
    String customerId, {
    required double amount,
    required String paymentType,
    required String paymentMode,
    required String paymentDate,
    String? reference,
    String? notes,
  }) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(
      busyCustomerIds: {...state.busyCustomerIds, customerId},
    );
    try {
      await _repo.recordCustomerPayment(
        customerId,
        amount: amount,
        paymentType: paymentType,
        paymentMode: paymentMode,
        paymentDate: paymentDate,
        reference: reference,
        notes: notes,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(
          busyCustomerIds: {...state.busyCustomerIds}..remove(customerId),
        );
        await Future.wait([
          loadCustomers(),
          loadCustomerLedger(customerId),
          loadReportsData(),
        ]);
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          busyCustomerIds: {...state.busyCustomerIds}..remove(customerId),
        );
      }
      rethrow;
    }
  }

  Future<GstinVerificationModel> verifyGstin(String gstin) {
    return _repo.verifyGstin(
      gstin,
      accountEmail: _currentAccountEmail(),
      branchId: _currentBranchId(),
    );
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setTypeFilter(String type) {
    state = state.copyWith(selectedTypeFilter: type);
  }

  void setBalanceFilter(String balance) {
    state = state.copyWith(selectedBalanceFilter: balance);
  }

  static String _friendlyError(Object e) {
    if (e is CustomerApiException) return e.message;
    return e.toString();
  }
}

final customersStateProvider =
    StateNotifierProvider<CustomersStateNotifier, CustomersState>((ref) {
  return CustomersStateNotifier(
    ref.watch(customersRepositoryProvider),
    ref,
  );
});

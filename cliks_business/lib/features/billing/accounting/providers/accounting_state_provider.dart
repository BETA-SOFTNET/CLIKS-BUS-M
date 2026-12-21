import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/providers/subscription_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/accounting_models.dart';
import '../repositories/accounting_repository.dart';

enum AccountingLoadStatus { initial, loading, loaded, error }

class AccountingResourceState<T> {
  final T data;
  final AccountingLoadStatus status;
  final String? error;
  final DateTime? lastFetchedAt;

  const AccountingResourceState({
    required this.data,
    this.status = AccountingLoadStatus.initial,
    this.error,
    this.lastFetchedAt,
  });

  bool get isLoading => status == AccountingLoadStatus.loading;
  bool get hasError => status == AccountingLoadStatus.error;
  bool get isLoaded => status == AccountingLoadStatus.loaded;

  bool isStale([Duration maxAge = const Duration(minutes: 2)]) {
    if (lastFetchedAt == null) return true;
    return DateTime.now().difference(lastFetchedAt!) > maxAge;
  }

  AccountingResourceState<T> copyWith({
    T? data,
    AccountingLoadStatus? status,
    String? error,
    bool clearError = false,
    DateTime? lastFetchedAt,
  }) {
    return AccountingResourceState<T>(
      data: data ?? this.data,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
    );
  }
}

class AccountingState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isSubmitting;
  final AccountingResourceState<AccountingSettingsModel> settings;
  final AccountingResourceState<ProfitLossModel> profitLoss;
  final AccountingResourceState<BalanceSheetModel> balanceSheet;
  final AccountingResourceState<List<ReceivableInvoiceModel>> receivables;
  final AccountingResourceState<List<PayablePurchaseModel>> payables;
  final AccountingResourceState<List<CustomerSummaryModel>> customers;
  final AccountingResourceState<List<AccountingExpenseModel>> expenses;
  final AccountingResourceState<List<AccountingBankAccountModel>> bankAccounts;
  final AccountingResourceState<List<GstReconciliationModel>> gstReconciliations;
  final AccountingResourceState<List<LedgerEntryModel>> ledgerEntries;

  const AccountingState({
    this.accountKey = '',
    this.branchScope = 'All Showrooms',
    this.generation = 0,
    this.isSubmitting = false,
    this.settings = const AccountingResourceState(
      data: AccountingSettingsModel(),
    ),
    this.profitLoss = const AccountingResourceState(
      data: ProfitLossModel(),
    ),
    this.balanceSheet = const AccountingResourceState(
      data: BalanceSheetModel(),
    ),
    this.receivables = const AccountingResourceState(data: []),
    this.payables = const AccountingResourceState(data: []),
    this.customers = const AccountingResourceState(data: []),
    this.expenses = const AccountingResourceState(data: []),
    this.bankAccounts = const AccountingResourceState(data: []),
    this.gstReconciliations = const AccountingResourceState(data: []),
    this.ledgerEntries = const AccountingResourceState(data: []),
  });

  factory AccountingState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return AccountingState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
    );
  }

  AccountingState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isSubmitting,
    AccountingResourceState<AccountingSettingsModel>? settings,
    AccountingResourceState<ProfitLossModel>? profitLoss,
    AccountingResourceState<BalanceSheetModel>? balanceSheet,
    AccountingResourceState<List<ReceivableInvoiceModel>>? receivables,
    AccountingResourceState<List<PayablePurchaseModel>>? payables,
    AccountingResourceState<List<CustomerSummaryModel>>? customers,
    AccountingResourceState<List<AccountingExpenseModel>>? expenses,
    AccountingResourceState<List<AccountingBankAccountModel>>? bankAccounts,
    AccountingResourceState<List<GstReconciliationModel>>? gstReconciliations,
    AccountingResourceState<List<LedgerEntryModel>>? ledgerEntries,
  }) {
    return AccountingState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      settings: settings ?? this.settings,
      profitLoss: profitLoss ?? this.profitLoss,
      balanceSheet: balanceSheet ?? this.balanceSheet,
      receivables: receivables ?? this.receivables,
      payables: payables ?? this.payables,
      customers: customers ?? this.customers,
      expenses: expenses ?? this.expenses,
      bankAccounts: bankAccounts ?? this.bankAccounts,
      gstReconciliations: gstReconciliations ?? this.gstReconciliations,
      ledgerEntries: ledgerEntries ?? this.ledgerEntries,
    );
  }

  /// Customers from GET /customers enriched/aggregated with any pending
  /// invoice dues from the active account's receivables.
  List<CustomerSummaryModel> get aggregatedCustomers {
    final Map<String, double> dueById = {};
    final Map<String, double> dueByName = {};
    for (final inv in receivables.data) {
      if (inv.pendingAmount <= 0) continue;
      if (inv.customerId.trim().isNotEmpty) {
        dueById[inv.customerId.trim()] =
            (dueById[inv.customerId.trim()] ?? 0.0) + inv.pendingAmount;
      }
      final nameKey = inv.customerName.trim().toLowerCase();
      if (nameKey.isNotEmpty) {
        dueByName[nameKey] = (dueByName[nameKey] ?? 0.0) + inv.pendingAmount;
      }
    }

    return customers.data.map((c) {
      if (c.outstanding > 0) return c;
      final byId = c.id.trim().isNotEmpty ? dueById[c.id.trim()] : null;
      final byName = dueByName[c.name.trim().toLowerCase()];
      final derivedDue = byId ?? byName ?? 0.0;
      if (derivedDue > 0) {
        return c.copyWith(outstanding: derivedDue);
      }
      return c;
    }).toList();
  }
}

class AccountingStateNotifier extends StateNotifier<AccountingState> {
  final SubscriptionAccess? subscriptionAccess;
  final AccountingRepository _repo;
  int _activeTabIndex = 0;

  AccountingStateNotifier({
    this.subscriptionAccess,
    required AccountingRepository repository,
    String accountKey = '',
    String branchScope = 'All Showrooms',
  })  : _repo = repository,
        super(
          AccountingState.fresh(
            accountKey: accountKey,
            branchScope: branchScope,
            generation: 0,
          ),
        );

  String? get _effectiveAccountEmail =>
      state.accountKey.trim().isEmpty || state.accountKey == 'loading'
          ? null
          : state.accountKey.trim();

  String? get _effectiveBranchId {
    final trimmed = state.branchScope.trim();
    if (trimmed.isEmpty || trimmed == 'All Showrooms') return null;
    return trimmed;
  }

  void updateContext({
    required String accountKey,
    required String branchScope,
  }) {
    final normalizedAccount = accountKey.trim().toLowerCase();
    final normalizedBranch = branchScope.trim();
    if (normalizedAccount == state.accountKey &&
        normalizedBranch == state.branchScope) {
      return;
    }
    final nextGen = state.generation + 1;
    state = AccountingState.fresh(
      accountKey: normalizedAccount,
      branchScope: normalizedBranch,
      generation: nextGen,
    );
    initializeIfNeeded(activeTabIndex: _activeTabIndex);
  }

  Future<void> initializeIfNeeded({int activeTabIndex = 0}) async {
    _activeTabIndex = activeTabIndex;
    await Future.wait([
      _fetchSettings(force: false),
      _fetchProfitLoss(force: false),
      _fetchBalanceSheet(force: false),
      _fetchCustomers(force: false),
      _fetchReceivables(force: false),
      _fetchBankAccounts(force: false),
      loadTabIfNeeded(activeTabIndex, force: false),
    ]);
  }

  Future<void> refreshCustomers() async {
    await _fetchCustomers(force: true);
  }

  Future<void> loadTabIfNeeded(int tabIndex, {bool force = false}) async {
    _activeTabIndex = tabIndex;
    switch (tabIndex) {
      case 0: // P & L
        await Future.wait([
          _fetchProfitLoss(force: force),
          _fetchLedgerEntries(force: force),
        ]);
        break;
      case 1: // Balance Sheet
        await _fetchBalanceSheet(force: force);
        break;
      case 2: // Receivables & Payables
        await Future.wait([
          _fetchReceivables(force: force),
          _fetchPayables(force: force),
          _fetchCustomers(force: force),
        ]);
        break;
      case 3: // Expenses
        await _fetchExpenses(force: force);
        break;
      case 4: // Cash & Bank
        await _fetchBankAccounts(force: force);
        break;
      case 5: // GST
        await Future.wait([
          _fetchGstReconciliations(force: force),
          _fetchBalanceSheet(force: force),
        ]);
        break;
      case 6: // Day Book
        await _fetchLedgerEntries(force: force);
        break;
    }
  }

  Future<void> refreshAll({int? activeTabIndex}) async {
    final tab = activeTabIndex ?? _activeTabIndex;
    await Future.wait([
      _fetchSettings(force: true),
      _fetchProfitLoss(force: true),
      _fetchBalanceSheet(force: true),
      loadTabIfNeeded(tab, force: true),
    ]);
  }

  Future<void> _fetchSettings({required bool force}) async {
    if (state.settings.isLoading) return;
    if (!force && state.settings.isLoaded && !state.settings.isStale()) return;

    final gen = state.generation;
    state = state.copyWith(
      settings: state.settings.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getSettings(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        settings: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        settings: state.settings.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> _fetchProfitLoss({required bool force}) async {
    if (state.profitLoss.isLoading) return;
    if (!force && state.profitLoss.isLoaded && !state.profitLoss.isStale()) {
      return;
    }

    final gen = state.generation;
    state = state.copyWith(
      profitLoss: state.profitLoss.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getProfitLoss(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        profitLoss: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        profitLoss: state.profitLoss.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> _fetchBalanceSheet({required bool force}) async {
    if (state.balanceSheet.isLoading) return;
    if (!force &&
        state.balanceSheet.isLoaded &&
        !state.balanceSheet.isStale()) {
      return;
    }

    final gen = state.generation;
    state = state.copyWith(
      balanceSheet: state.balanceSheet.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getBalanceSheet(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        balanceSheet: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        balanceSheet: state.balanceSheet.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> _fetchReceivables({required bool force}) async {
    if (state.receivables.isLoading) return;
    if (!force && state.receivables.isLoaded && !state.receivables.isStale()) {
      return;
    }

    final gen = state.generation;
    state = state.copyWith(
      receivables: state.receivables.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getBillingInvoices(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        receivables: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        receivables: state.receivables.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> _fetchPayables({required bool force}) async {
    if (state.payables.isLoading) return;
    if (!force && state.payables.isLoaded && !state.payables.isStale()) return;

    final gen = state.generation;
    state = state.copyWith(
      payables: state.payables.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getPurchases(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        payables: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        payables: state.payables.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> _fetchCustomers({required bool force}) async {
    if (state.customers.isLoading) return;
    if (!force && state.customers.isLoaded && !state.customers.isStale()) {
      return;
    }

    final gen = state.generation;
    state = state.copyWith(
      customers: state.customers.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getCustomers(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        customers: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        customers: state.customers.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> _fetchExpenses({required bool force}) async {
    if (state.expenses.isLoading) return;
    if (!force && state.expenses.isLoaded && !state.expenses.isStale()) return;

    final gen = state.generation;
    state = state.copyWith(
      expenses: state.expenses.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getExpenses(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        expenses: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        expenses: state.expenses.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> _fetchBankAccounts({required bool force}) async {
    if (state.bankAccounts.isLoading) return;
    if (!force &&
        state.bankAccounts.isLoaded &&
        !state.bankAccounts.isStale()) {
      return;
    }

    final gen = state.generation;
    state = state.copyWith(
      bankAccounts: state.bankAccounts.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getBankAccounts(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        bankAccounts: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        bankAccounts: state.bankAccounts.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> _fetchGstReconciliations({required bool force}) async {
    if (state.gstReconciliations.isLoading) return;
    if (!force &&
        state.gstReconciliations.isLoaded &&
        !state.gstReconciliations.isStale()) {
      return;
    }

    final gen = state.generation;
    state = state.copyWith(
      gstReconciliations: state.gstReconciliations.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getGstReconciliations(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        gstReconciliations: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        gstReconciliations: state.gstReconciliations.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> _fetchLedgerEntries({required bool force}) async {
    if (state.ledgerEntries.isLoading) return;
    if (!force &&
        state.ledgerEntries.isLoaded &&
        !state.ledgerEntries.isStale()) {
      return;
    }

    final gen = state.generation;
    state = state.copyWith(
      ledgerEntries: state.ledgerEntries.copyWith(
        status: AccountingLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getLedger(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        ledgerEntries: AccountingResourceState(
          data: result,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        ledgerEntries: state.ledgerEntries.copyWith(
          status: AccountingLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  // ==================== MUTATIONS ====================

  Future<void> updateSettings(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final updated = await _repo.updateSettings(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        settings: AccountingResourceState(
          data: updated,
          status: AccountingLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> createLedgerEntry({
    required String entryType,
    required String date,
    required double amount,
    required String category,
    required String mode,
    String notes = '',
    String status = 'Completed',
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.createLedgerEntry(
        entryType: entryType,
        date: date,
        amount: amount,
        category: category,
        mode: mode,
        notes: notes,
        status: status,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchLedgerEntries(force: true),
        _fetchProfitLoss(force: true),
        _fetchBalanceSheet(force: true),
        if (state.expenses.isLoaded) _fetchExpenses(force: true),
        if (state.bankAccounts.isLoaded) _fetchBankAccounts(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> recordInvoicePayment({
    required String invoiceId,
    required double amount,
    required String mode,
    String? date,
    String? notes,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.recordInvoicePayment(
        invoiceId: invoiceId,
        amount: amount,
        mode: mode,
        date: date,
        notes: notes,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchReceivables(force: true),
        _fetchCustomers(force: true),
        _fetchProfitLoss(force: true),
        _fetchBalanceSheet(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> createBankAccount({
    required String bankName,
    required String accountHolder,
    required String accountNumber,
    required String ifsc,
    required String branch,
    required double currentBalance,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final account = _effectiveAccountEmail;
      final branchId = _effectiveBranchId;
      final access = subscriptionAccess;
      Future<void> submit() async {
        await _repo.createBankAccount(
        bankName: bankName,
        accountHolder: accountHolder,
        accountNumber: accountNumber,
        ifsc: ifsc,
        branch: branch,
        currentBalance: currentBalance,
        accountEmail: account,
        branchId: branchId,
      );
      }
      if (access == null) {
        await submit();
      } else {
        await access.create(
          BusinessQuota.bankAccounts,
          (_) async => (await _repo.getBankAccounts(
          accountEmail: account,
          branchId: allShowroomsForSubscriptionUsage,
        )).length,
          submit,
        );
      }
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchBankAccounts(force: true),
        _fetchBalanceSheet(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> updateBankAccount({
    required String accountId,
    required Map<String, dynamic> payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.updateBankAccount(
        accountId: accountId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchBankAccounts(force: true),
        _fetchBalanceSheet(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deleteBankAccount(String accountId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.deleteBankAccount(
        accountId: accountId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchBankAccounts(force: true),
        _fetchBalanceSheet(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> depositToAccount({
    required String accountId,
    required double amount,
    required String notes,
    required String date,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.depositToAccount(
        accountId: accountId,
        amount: amount,
        notes: notes,
        date: date,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchBankAccounts(force: true),
        _fetchBalanceSheet(force: true),
        if (state.ledgerEntries.isLoaded) _fetchLedgerEntries(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> withdrawFromAccount({
    required String accountId,
    required double amount,
    required String notes,
    required String date,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.withdrawFromAccount(
        accountId: accountId,
        amount: amount,
        notes: notes,
        date: date,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchBankAccounts(force: true),
        _fetchBalanceSheet(force: true),
        if (state.ledgerEntries.isLoaded) _fetchLedgerEntries(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> transferBetweenAccounts({
    required dynamic fromAccId,
    required dynamic toAccId,
    required double amount,
    required String notes,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.transferBetweenAccounts(
        fromAccId: fromAccId,
        toAccId: toAccId,
        amount: amount,
        notes: notes,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchBankAccounts(force: true),
        _fetchBalanceSheet(force: true),
        if (state.ledgerEntries.isLoaded) _fetchLedgerEntries(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }
}

final accountingRepositoryProvider = Provider<AccountingRepository>((ref) {
  return AccountingRepository();
});

final accountingStateProvider =
    StateNotifierProvider<AccountingStateNotifier, AccountingState>((ref) {
  final repo = ref.watch(accountingRepositoryProvider);
  final activeAccount = ref.read(activeAccountProvider);
  final branchScope = ref.read(selectedShowroomScopeProvider);

  final accountKey = (activeAccount.email.trim().isNotEmpty
          ? activeAccount.email
          : activeAccount.id)
      .trim()
      .toLowerCase();

  final notifier = AccountingStateNotifier(
    subscriptionAccess: ref.read(subscriptionAccessProvider),
    repository: repo,
    accountKey: accountKey,
    branchScope: branchScope,
  );

  ref.listen<dynamic>(activeAccountProvider, (prev, next) {
    final nextKey = (next.email.toString().trim().isNotEmpty
            ? next.email.toString()
            : next.id.toString())
        .trim()
        .toLowerCase();
    final currentBranch = ref.read(selectedShowroomScopeProvider);
    notifier.updateContext(accountKey: nextKey, branchScope: currentBranch);
  });

  ref.listen<String>(selectedShowroomScopeProvider, (prev, nextBranch) {
    final currentAcc = ref.read(activeAccountProvider);
    final currentKey = (currentAcc.email.trim().isNotEmpty
            ? currentAcc.email
            : currentAcc.id)
        .trim()
        .toLowerCase();
    notifier.updateContext(accountKey: currentKey, branchScope: nextBranch);
  });

  return notifier;
});

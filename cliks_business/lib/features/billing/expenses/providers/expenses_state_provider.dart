import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/expenses_models.dart';
import '../repositories/expenses_repository.dart';
import '../services/expenses_api_service.dart';

enum ExpensesLoadStatus { initial, loading, loaded, error }

class ExpensesResourceState<T> {
  final T data;
  final ExpensesLoadStatus status;
  final String? error;
  final DateTime? lastFetchedAt;

  const ExpensesResourceState({
    required this.data,
    this.status = ExpensesLoadStatus.initial,
    this.error,
    this.lastFetchedAt,
  });

  bool get isLoading => status == ExpensesLoadStatus.loading;
  bool get hasError => status == ExpensesLoadStatus.error;
  bool get isLoaded => status == ExpensesLoadStatus.loaded;

  bool isStale([Duration maxAge = const Duration(minutes: 2)]) {
    if (lastFetchedAt == null) return true;
    return DateTime.now().difference(lastFetchedAt!) > maxAge;
  }

  ExpensesResourceState<T> copyWith({
    T? data,
    ExpensesLoadStatus? status,
    String? error,
    bool clearError = false,
    DateTime? lastFetchedAt,
  }) {
    return ExpensesResourceState<T>(
      data: data ?? this.data,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
    );
  }
}

class ExpensesState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isSubmitting;
  final ExpensesResourceState<List<ExpenseApiRecord>> expenses;
  final ExpensesResourceState<List<RecurringExpenseModel>> recurring;
  final ExpensesResourceState<List<ExpenseBudgetModel>> budgets;
  final ExpensesResourceState<List<ExpenseClaimModel>> claims;
  final ExpensesResourceState<List<StaffEmployeeModel>> employees;

  const ExpensesState({
    this.accountKey = '',
    this.branchScope = 'All Showrooms',
    this.generation = 0,
    this.isSubmitting = false,
    this.expenses = const ExpensesResourceState(data: []),
    this.recurring = const ExpensesResourceState(data: []),
    this.budgets = const ExpensesResourceState(data: []),
    this.claims = const ExpensesResourceState(data: []),
    this.employees = const ExpensesResourceState(data: []),
  });

  factory ExpensesState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return ExpensesState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
    );
  }

  /// Month-to-date total operational costs derived strictly from backend expenses.
  double get totalOperationalCostsMtd {
    final items = expenses.data;
    if (items.isEmpty) return 0.0;
    final now = DateTime.now();
    double mtdSum = 0.0;
    bool anyCurrentMonth = false;
    for (final e in items) {
      final dt = DateTime.tryParse(e.date.trim());
      if (dt != null && dt.year == now.year && dt.month == now.month) {
        mtdSum += e.totalPaid;
        anyCurrentMonth = true;
      }
    }
    if (anyCurrentMonth) return mtdSum;
    return items.fold<double>(0.0, (sum, e) => sum + e.totalPaid);
  }

  /// Eligible GST Input Tax Credits strictly from backend itcClaim fields.
  double get totalItcCredits {
    return expenses.data.fold<double>(0.0, (sum, e) => sum + e.itcClaim);
  }

  /// Count of active monthly recurring expenses from backend.
  int get activeMonthlyRecurringsCount {
    return recurring.data.where((r) => r.isActiveMonthly).length;
  }

  ExpensesState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isSubmitting,
    ExpensesResourceState<List<ExpenseApiRecord>>? expenses,
    ExpensesResourceState<List<RecurringExpenseModel>>? recurring,
    ExpensesResourceState<List<ExpenseBudgetModel>>? budgets,
    ExpensesResourceState<List<ExpenseClaimModel>>? claims,
    ExpensesResourceState<List<StaffEmployeeModel>>? employees,
  }) {
    return ExpensesState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      expenses: expenses ?? this.expenses,
      recurring: recurring ?? this.recurring,
      budgets: budgets ?? this.budgets,
      claims: claims ?? this.claims,
      employees: employees ?? this.employees,
    );
  }
}

class ExpensesStateNotifier extends StateNotifier<ExpensesState> {
  final ExpensesRepository _repo;
  int _activeTabIndex = 0;

  ExpensesStateNotifier({
    required ExpensesRepository repository,
    String accountKey = '',
    String branchScope = 'All Showrooms',
  })  : _repo = repository,
        super(
          ExpensesState.fresh(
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
    state = ExpensesState.fresh(
      accountKey: normalizedAccount,
      branchScope: normalizedBranch,
      generation: nextGen,
    );
    initializeIfNeeded(activeTabIndex: _activeTabIndex);
  }

  Future<void> initializeIfNeeded({int activeTabIndex = 0}) async {
    _activeTabIndex = activeTabIndex;
    await Future.wait([
      _fetchExpenses(force: false),
      _fetchRecurring(force: false),
      _fetchEmployees(force: false),
      loadTabIfNeeded(activeTabIndex, force: false),
    ]);
  }

  Future<void> loadTabIfNeeded(int tabIndex, {bool force = false}) async {
    _activeTabIndex = tabIndex;
    switch (tabIndex) {
      case 0:
        await Future.wait([
          _fetchExpenses(force: force),
          _fetchRecurring(force: force),
        ]);
        break;
      case 1:
        await _fetchRecurring(force: force);
        break;
      case 2:
        await _fetchBudgets(force: force);
        break;
      case 3:
        await Future.wait([
          _fetchClaims(force: force),
          _fetchEmployees(force: force),
        ]);
        break;
    }
  }

  Future<void> ensureEmployeesLoaded({bool force = false}) =>
      _fetchEmployees(force: force);

  Future<void> refreshAll({int? activeTabIndex}) async {
    final tab = activeTabIndex ?? _activeTabIndex;
    await Future.wait([
      _fetchExpenses(force: true),
      _fetchRecurring(force: true),
      _fetchBudgets(force: true),
      _fetchClaims(force: true),
      _fetchEmployees(force: true),
      loadTabIfNeeded(tab, force: true),
    ]);
  }

  Future<void> _fetchExpenses({required bool force}) async {
    if (state.expenses.isLoading) return;
    if (!force && state.expenses.isLoaded && !state.expenses.isStale()) return;

    final gen = state.generation;
    state = state.copyWith(
      expenses: state.expenses.copyWith(
        status: ExpensesLoadStatus.loading,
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
        expenses: ExpensesResourceState(
          data: result,
          status: ExpensesLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is ExpensesApiException ? e.message : e.toString();
      state = state.copyWith(
        expenses: state.expenses.copyWith(
          status: ExpensesLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> _fetchRecurring({required bool force}) async {
    if (state.recurring.isLoading) return;
    if (!force && state.recurring.isLoaded && !state.recurring.isStale()) return;

    final gen = state.generation;
    state = state.copyWith(
      recurring: state.recurring.copyWith(
        status: ExpensesLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getRecurring(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        recurring: ExpensesResourceState(
          data: result,
          status: ExpensesLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is ExpensesApiException ? e.message : e.toString();
      state = state.copyWith(
        recurring: state.recurring.copyWith(
          status: ExpensesLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> _fetchBudgets({required bool force}) async {
    if (state.budgets.isLoading) return;
    if (!force && state.budgets.isLoaded && !state.budgets.isStale()) return;

    final gen = state.generation;
    state = state.copyWith(
      budgets: state.budgets.copyWith(
        status: ExpensesLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getBudgets(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        budgets: ExpensesResourceState(
          data: result,
          status: ExpensesLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is ExpensesApiException ? e.message : e.toString();
      state = state.copyWith(
        budgets: state.budgets.copyWith(
          status: ExpensesLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> _fetchClaims({required bool force}) async {
    if (state.claims.isLoading) return;
    if (!force && state.claims.isLoaded && !state.claims.isStale()) return;

    final gen = state.generation;
    state = state.copyWith(
      claims: state.claims.copyWith(
        status: ExpensesLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getClaims(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        claims: ExpensesResourceState(
          data: result,
          status: ExpensesLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is ExpensesApiException ? e.message : e.toString();
      state = state.copyWith(
        claims: state.claims.copyWith(
          status: ExpensesLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> _fetchEmployees({required bool force}) async {
    if (state.employees.isLoading) return;
    if (!force && state.employees.isLoaded && !state.employees.isStale()) return;

    final gen = state.generation;
    state = state.copyWith(
      employees: state.employees.copyWith(
        status: ExpensesLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final result = await _repo.getEmployees(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        employees: ExpensesResourceState(
          data: result,
          status: ExpensesLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is ExpensesApiException ? e.message : e.toString();
      state = state.copyWith(
        employees: state.employees.copyWith(
          status: ExpensesLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  // ==================== MUTATIONS ====================

  Future<void> createExpense(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.createExpense(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchExpenses(force: true),
        if (state.budgets.isLoaded) _fetchBudgets(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> createRecurring(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.createRecurring(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchRecurring(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> updateRecurring(
    String recurringId,
    Map<String, dynamic> payload,
  ) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.updateRecurring(
        recurringId: recurringId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchRecurring(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deleteRecurring(String recurringId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.deleteRecurring(
        recurringId: recurringId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchRecurring(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<String> sendRecurringReminder(
    String recurringId, {
    String channel = 'whatsapp',
  }) async {
    return _repo.sendRecurringReminder(
      recurringId: recurringId,
      channel: channel,
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
  }

  Future<void> createBudget(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.createBudget(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchBudgets(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> updateBudget(
    String budgetId,
    Map<String, dynamic> payload,
  ) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.updateBudget(
        budgetId: budgetId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchBudgets(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deleteBudget(String budgetId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.deleteBudget(
        budgetId: budgetId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchBudgets(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> createClaim(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.createClaim(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchClaims(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> approveClaim(String claimId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.approveClaim(
        claimId: claimId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchClaims(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> rejectClaim(String claimId, String reason) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.rejectClaim(
        claimId: claimId,
        reason: reason,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchClaims(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> payClaim(String claimId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.payClaim(
        claimId: claimId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        _fetchClaims(force: true),
        _fetchExpenses(force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deleteClaim(String claimId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.deleteClaim(
        claimId: claimId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchClaims(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }
}

final expensesRepositoryProvider = Provider<ExpensesRepository>((ref) {
  return ExpensesRepository();
});

final expensesStateProvider =
    StateNotifierProvider<ExpensesStateNotifier, ExpensesState>((ref) {
  final repo = ref.watch(expensesRepositoryProvider);
  final activeAccount = ref.read(activeAccountProvider);
  final branchScope = ref.read(selectedShowroomScopeProvider);

  final accountKey = (activeAccount.email.trim().isNotEmpty
          ? activeAccount.email
          : activeAccount.id)
      .trim()
      .toLowerCase();

  final notifier = ExpensesStateNotifier(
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

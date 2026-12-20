import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../hr_staff/models/hr_staff_models.dart';
import '../../hr_staff/providers/hr_staff_state_provider.dart';
import '../models/hr_payroll_models.dart';
import '../repositories/hr_payroll_repository.dart';

class HrPayrollState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final String selectedMonth; // '' = All Months, or 'YYYY-MM'
  final HrSectionState<List<HrPayrollRecord>> register;
  final HrSectionState<List<HrPayrollLoan>> loans;
  final HrSectionState<List<HrPayrollAdvance>> advances;
  final bool loansEndpointUnavailable;
  final bool advancesEndpointUnavailable;
  final bool isMutating;

  const HrPayrollState({
    required this.accountKey,
    required this.branchScope,
    required this.generation,
    required this.selectedMonth,
    required this.register,
    required this.loans,
    required this.advances,
    this.loansEndpointUnavailable = false,
    this.advancesEndpointUnavailable = false,
    this.isMutating = false,
  });

  factory HrPayrollState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
    String selectedMonth = '',
  }) {
    return HrPayrollState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
      selectedMonth: selectedMonth,
      register: const HrSectionState<List<HrPayrollRecord>>(data: []),
      loans: const HrSectionState<List<HrPayrollLoan>>(data: []),
      advances: const HrSectionState<List<HrPayrollAdvance>>(data: []),
    );
  }

  HrPayrollState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    String? selectedMonth,
    HrSectionState<List<HrPayrollRecord>>? register,
    HrSectionState<List<HrPayrollLoan>>? loans,
    HrSectionState<List<HrPayrollAdvance>>? advances,
    bool? loansEndpointUnavailable,
    bool? advancesEndpointUnavailable,
    bool? isMutating,
  }) {
    return HrPayrollState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      selectedMonth: selectedMonth ?? this.selectedMonth,
      register: register ?? this.register,
      loans: loans ?? this.loans,
      advances: advances ?? this.advances,
      loansEndpointUnavailable:
          loansEndpointUnavailable ?? this.loansEndpointUnavailable,
      advancesEndpointUnavailable:
          advancesEndpointUnavailable ?? this.advancesEndpointUnavailable,
      isMutating: isMutating ?? this.isMutating,
    );
  }

  double get totalMonthlyExpense => register.data.fold<double>(
        0,
        (sum, r) => sum + r.netPay,
      );

  double get totalCompliancePfEsi => register.data.fold<double>(
        0,
        (sum, r) {
          final effEpf = r.epf > 0 ? r.epf : (r.baseSalary * 0.12).roundToDouble();
          return sum + effEpf + r.esi;
        },
      );

  double get totalLoansOutstanding => loans.data.fold<double>(
        0,
        (sum, l) => sum + l.remainingBalance,
      );

  double get totalAdvancesDisbursed => advances.data.fold<double>(
        0,
        (sum, a) => sum + a.amount,
      );

  int get generatedPayslipsCount =>
      register.data.where((r) => r.hasPayslip).length;
}

final hrPayrollRepositoryProvider = Provider<HrPayrollRepository>((ref) {
  return HrPayrollRepository();
});

class HrPayrollStateNotifier extends StateNotifier<HrPayrollState> {
  final HrPayrollRepository _repo;
  bool _initialized = false;

  HrPayrollStateNotifier({
    required HrPayrollRepository repository,
    String accountKey = '',
    String branchScope = 'All Showrooms',
  })  : _repo = repository,
        super(
          HrPayrollState.fresh(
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
    final normalizedAccount = accountKey.trim().toLowerCase();
    final normalizedBranch = branchScope.trim().isEmpty
        ? 'All Showrooms'
        : branchScope.trim();

    if (normalizedAccount == state.accountKey &&
        normalizedBranch == state.branchScope) {
      return;
    }

    final nextGen = state.generation + 1;
    state = HrPayrollState.fresh(
      accountKey: normalizedAccount,
      branchScope: normalizedBranch,
      generation: nextGen,
      selectedMonth: state.selectedMonth,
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
      loadPayroll(),
      loadLoans(),
      loadAdvances(),
    ]);
  }

  Future<void> setMonth(String monthApiValue) async {
    if (monthApiValue == state.selectedMonth) return;
    state = state.copyWith(selectedMonth: monthApiValue);
    await loadPayroll(monthOverride: monthApiValue);
  }

  Future<void> loadPayroll({String? monthOverride}) async {
    final gen = state.generation;
    final targetMonth = monthOverride ?? state.selectedMonth;
    state = state.copyWith(
      register: state.register.copyWith(
        status: HrLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final records = await _repo.getPayroll(
        month: targetMonth.isEmpty ? null : targetMonth,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      final embeddedLoans = records
          .map((r) => r.embeddedLoan)
          .whereType<HrPayrollLoan>()
          .toList();
      final embeddedAdvances = records
          .map((r) => r.embeddedAdvance)
          .whereType<HrPayrollAdvance>()
          .toList();
      state = state.copyWith(
        register: HrSectionState<List<HrPayrollRecord>>(
          data: records,
          status: HrLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
        loans: embeddedLoans.isNotEmpty
            ? HrSectionState<List<HrPayrollLoan>>(
                data: embeddedLoans,
                status: HrLoadStatus.loaded,
                lastFetchedAt: DateTime.now(),
                endpointUnavailable: state.loansEndpointUnavailable,
              )
            : null,
        advances: embeddedAdvances.isNotEmpty
            ? HrSectionState<List<HrPayrollAdvance>>(
                data: embeddedAdvances,
                status: HrLoadStatus.loaded,
                lastFetchedAt: DateTime.now(),
                endpointUnavailable: state.advancesEndpointUnavailable,
              )
            : null,
      );
    } catch (e) {
      if (gen != state.generation) return;
      state = state.copyWith(
        register: state.register.copyWith(
          status: HrLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> loadLoans() async {
    final gen = state.generation;
    state = state.copyWith(
      loans: state.loans.copyWith(status: HrLoadStatus.loading, clearError: true),
    );
    try {
      final res = await _repo.getLoans(
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(
        loansEndpointUnavailable: res.endpointUnavailable,
        loans: HrSectionState<List<HrPayrollLoan>>(
          data: res.endpointUnavailable ? state.loans.data : res.data,
          status: HrLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
          endpointUnavailable: res.endpointUnavailable,
        ),
      );
    } catch (e) {
      if (gen != state.generation) return;
      state = state.copyWith(
        loans: state.loans.copyWith(
          status: HrLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<void> loadAdvances() async {
    final gen = state.generation;
    state = state.copyWith(
      advances: state.advances.copyWith(status: HrLoadStatus.loading, clearError: true),
    );
    try {
      final res = await _repo.getAdvances(
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (gen != state.generation) return;
      state = state.copyWith(
        advancesEndpointUnavailable: res.endpointUnavailable,
        advances: HrSectionState<List<HrPayrollAdvance>>(
          data: res.endpointUnavailable ? state.advances.data : res.data,
          status: HrLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
          endpointUnavailable: res.endpointUnavailable,
        ),
      );
    } catch (e) {
      if (gen != state.generation) return;
      state = state.copyWith(
        advances: state.advances.copyWith(
          status: HrLoadStatus.error,
          error: e.toString(),
        ),
      );
    }
  }

  Future<HrPayrollProcessResult> processPayroll({
    required String month,
    required List<dynamic> employeeIds,
    bool includeAttendance = true,
  }) async {
    state = state.copyWith(isMutating: true);
    try {
      final result = await _repo.processPayroll(
        month: month,
        employeeIds: employeeIds,
        includeAttendance: includeAttendance,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      await loadPayroll();
      return result;
    } finally {
      state = state.copyWith(isMutating: false);
    }
  }

  Future<HrPayrollRecord> releaseSalary({
    required HrPayrollRecord record,
    required String paymentMode,
    required String paymentDate,
    required String referenceNo,
  }) async {
    if (record.isPaid) {
      throw StateError('Salary for ${record.employeeName} is already paid.');
    }
    state = state.copyWith(isMutating: true);
    try {
      final updated = await _repo.releaseSalary(
        payrollId: record.id,
        paymentMode: paymentMode,
        paymentDate: paymentDate,
        referenceNo: referenceNo,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      await loadPayroll();
      return updated;
    } finally {
      state = state.copyWith(isMutating: false);
    }
  }

  Future<HrPayrollRecord> updatePayroll({
    required HrPayrollRecord record,
    double? bonus,
    double? deductions,
  }) async {
    if (record.isPaid) {
      throw StateError('Paid payroll records cannot be edited directly.');
    }
    state = state.copyWith(isMutating: true);
    try {
      final updated = await _repo.updatePayroll(
        payrollId: record.id,
        bonus: bonus,
        deductions: deductions,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      await loadPayroll();
      return updated;
    } finally {
      state = state.copyWith(isMutating: false);
    }
  }

  Future<void> deletePayroll(HrPayrollRecord record) async {
    if (record.isPaid) {
      throw StateError('Paid payroll records cannot be deleted.');
    }
    state = state.copyWith(isMutating: true);
    try {
      await _repo.deletePayroll(
        payrollId: record.id,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      await loadPayroll();
    } finally {
      state = state.copyWith(isMutating: false);
    }
  }

  Future<HrPayrollLoan> allocateLoan({
    required dynamic employeeId,
    required String employeeName,
    required double amount,
    required int emiMonths,
    double interestRate = 0,
  }) async {
    state = state.copyWith(isMutating: true);
    try {
      final loan = await _repo.createLoan(
        employeeId: employeeId,
        employeeName: employeeName,
        amount: amount,
        emiMonths: emiMonths,
        interestRate: interestRate,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (state.loansEndpointUnavailable) {
        state = state.copyWith(
          loans: state.loans.copyWith(
            data: [loan, ...state.loans.data],
            status: HrLoadStatus.loaded,
          ),
        );
      } else {
        await loadLoans();
      }
      return loan;
    } finally {
      state = state.copyWith(isMutating: false);
    }
  }

  Future<HrPayrollAdvance> disburseAdvance({
    required dynamic employeeId,
    required String employeeName,
    required double amount,
    required String reason,
    String? recoveryMonth,
  }) async {
    state = state.copyWith(isMutating: true);
    try {
      final adv = await _repo.createAdvance(
        employeeId: employeeId,
        employeeName: employeeName,
        amount: amount,
        reason: reason,
        recoveryMonth: recoveryMonth,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (state.advancesEndpointUnavailable) {
        state = state.copyWith(
          advances: state.advances.copyWith(
            data: [adv, ...state.advances.data],
            status: HrLoadStatus.loaded,
          ),
        );
      } else {
        await loadAdvances();
      }
      return adv;
    } finally {
      state = state.copyWith(isMutating: false);
    }
  }

  Future<bool> deleteLoan(HrPayrollLoan loan) async {
    state = state.copyWith(isMutating: true);
    try {
      final deletedOnServer = await _repo.deleteLoan(
        loanId: loan.id,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (deletedOnServer) {
        await loadLoans();
      }
      return deletedOnServer;
    } finally {
      state = state.copyWith(isMutating: false);
    }
  }

  Future<bool> deleteAdvance(HrPayrollAdvance adv) async {
    state = state.copyWith(isMutating: true);
    try {
      final deletedOnServer = await _repo.deleteAdvance(
        advanceId: adv.id,
        branchId: _activeBranchId,
        accountEmail: _activeAccountEmail,
      );
      if (deletedOnServer) {
        await loadAdvances();
      }
      return deletedOnServer;
    } finally {
      state = state.copyWith(isMutating: false);
    }
  }
}

final hrPayrollStateProvider =
    StateNotifierProvider<HrPayrollStateNotifier, HrPayrollState>((ref) {
  final repo = ref.watch(hrPayrollRepositoryProvider);
  final staffState = ref.read(hrStaffStateProvider);
  final notifier = HrPayrollStateNotifier(
    repository: repo,
    accountKey: staffState.accountKey,
    branchScope: staffState.branchScope,
  );
  ref.listen<HrStaffState>(hrStaffStateProvider, (prev, next) {
    if (prev?.accountKey != next.accountKey ||
        prev?.branchScope != next.branchScope) {
      notifier.updateContext(
        accountKey: next.accountKey,
        branchScope: next.branchScope,
      );
    }
  });
  return notifier;
});

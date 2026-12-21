import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/providers/subscription_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/hr_staff_models.dart';
import '../repositories/hr_staff_repository.dart';
import '../services/hr_staff_api_service.dart';

class HrStaffState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isSubmitting;
  final Set<String> processingClaimIds;
  final HrSectionState<List<HrStaffEmployeeModel>> employees;
  final HrSectionState<List<HrStaffClaimModel>> claims;
  final HrSectionState<List<HrAttendanceLogModel>> attendanceLogs;
  final String selectedAttendanceDate;

  const HrStaffState({
    this.accountKey = '',
    this.branchScope = 'All Showrooms',
    this.generation = 0,
    this.isSubmitting = false,
    this.processingClaimIds = const {},
    this.employees = const HrSectionState(data: []),
    this.claims = const HrSectionState(data: []),
    this.attendanceLogs = const HrSectionState(data: []),
    this.selectedAttendanceDate = '',
  });

  factory HrStaffState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return HrStaffState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
      selectedAttendanceDate: formatLocalYyyyMmDd(DateTime.now()),
    );
  }

  HrStaffSummaryModel get summary =>
      HrStaffSummaryModel.fromEmployees(employees.data);

  bool isClaimProcessing(String idOrClaimId) =>
      processingClaimIds.contains(idOrClaimId);

  HrStaffState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isSubmitting,
    Set<String>? processingClaimIds,
    HrSectionState<List<HrStaffEmployeeModel>>? employees,
    HrSectionState<List<HrStaffClaimModel>>? claims,
    HrSectionState<List<HrAttendanceLogModel>>? attendanceLogs,
    String? selectedAttendanceDate,
  }) {
    return HrStaffState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      processingClaimIds: processingClaimIds ?? this.processingClaimIds,
      employees: employees ?? this.employees,
      claims: claims ?? this.claims,
      attendanceLogs: attendanceLogs ?? this.attendanceLogs,
      selectedAttendanceDate:
          selectedAttendanceDate ?? this.selectedAttendanceDate,
    );
  }
}

class HrStaffStateNotifier extends StateNotifier<HrStaffState> {
  final SubscriptionAccess? subscriptionAccess;
  final HrStaffRepository _repo;
  int _activeTabIndex = 0;

  HrStaffStateNotifier({
    this.subscriptionAccess,
    required HrStaffRepository repository,
    required String accountKey,
    required String branchScope,
  })  : _repo = repository,
        super(
          HrStaffState.fresh(
            accountKey: accountKey,
            branchScope: branchScope,
            generation: 1,
          ),
        );

  String? get _effectiveAccountEmail {
    final k = state.accountKey.trim().toLowerCase();
    if (k.isEmpty || k == 'loading') return null;
    return k;
  }

  String? get _effectiveBranchId {
    final b = state.branchScope.trim();
    if (b.isEmpty || b == 'All Showrooms') return null;
    return b;
  }

  /// Clears previous business/branch data synchronously before loading fresh records.
  void updateContext({
    required String accountKey,
    required String branchScope,
  }) {
    final cleanKey = accountKey.trim().toLowerCase();
    final normalizedAccount = cleanKey == 'loading' ? '' : cleanKey;
    final normalizedBranch =
        branchScope.trim().isEmpty ? 'All Showrooms' : branchScope.trim();
    if (normalizedAccount == state.accountKey &&
        normalizedBranch == state.branchScope) {
      return;
    }

    HrStaffApiService.invalidateAuthCache(
      state.accountKey.isNotEmpty ? state.accountKey : null,
    );

    final nextGen = state.generation + 1;
    state = HrStaffState.fresh(
      accountKey: normalizedAccount,
      branchScope: normalizedBranch,
      generation: nextGen,
    );
    initializeIfNeeded(activeTabIndex: _activeTabIndex);
  }

  /// Preloads all three documented read endpoints from `books_hr_api_documentation.md`
  /// (`GET /staffing/employees`, `GET /attendance/logs`, `GET /expenses/claims`)
  /// so KPIs, counts, and logs reflect the full HR section state immediately.
  Future<void> initializeIfNeeded({int activeTabIndex = 0}) async {
    _activeTabIndex = activeTabIndex;
    await Future.wait([
      _fetchEmployees(force: false),
      _fetchAttendanceLogs(force: false),
      _fetchClaims(force: false),
    ]);
  }

  Future<void> loadTabIfNeeded(int tabIndex, {bool force = false}) async {
    _activeTabIndex = tabIndex;
    switch (tabIndex) {
      case 0:
        await _fetchEmployees(force: force);
        break;
      case 1:
        await Future.wait([
          _fetchEmployees(force: force),
          _fetchAttendanceLogs(force: force),
        ]);
        break;
      case 2:
        await _fetchEmployees(force: force);
        break;
      case 3:
        await Future.wait([
          _fetchClaims(force: force),
          _fetchEmployees(force: force),
        ]);
        break;
    }
  }

  Future<void> refreshAll({int? activeTabIndex}) async {
    if (activeTabIndex != null) _activeTabIndex = activeTabIndex;
    await Future.wait([
      _fetchEmployees(force: true),
      _fetchAttendanceLogs(force: true),
      _fetchClaims(force: true),
    ]);
  }

  Future<void> fetchAttendanceForDate(String yyyyMmDd) async {
    final clean = yyyyMmDd.trim();
    if (clean.isEmpty) return;
    state = state.copyWith(selectedAttendanceDate: clean);
    await _fetchAttendanceLogs(force: true, dateOverride: clean);
  }

  // ==================== FETCHERS ====================

  Future<void> _fetchEmployees({required bool force}) async {
    if (state.employees.isLoading) return;
    if (!force && state.employees.isLoaded && !state.employees.isStale()) return;

    final gen = state.generation;
    state = state.copyWith(
      employees: state.employees.copyWith(
        status: HrLoadStatus.loading,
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
        employees: HrSectionState(
          data: result,
          status: HrLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is HrStaffApiException ? e.message : e.toString();
      state = state.copyWith(
        employees: state.employees.copyWith(
          status: HrLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> _fetchAttendanceLogs({
    required bool force,
    String? dateOverride,
  }) async {
    if (state.attendanceLogs.isLoading && dateOverride == null) return;
    if (!force &&
        state.attendanceLogs.isLoaded &&
        !state.attendanceLogs.isStale() &&
        dateOverride == null) {
      return;
    }

    final gen = state.generation;
    final targetDate = dateOverride ??
        (state.selectedAttendanceDate.isNotEmpty
            ? state.selectedAttendanceDate
            : formatLocalYyyyMmDd(DateTime.now()));
    state = state.copyWith(
      attendanceLogs: state.attendanceLogs.copyWith(
        status: HrLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final res = await _repo.getAttendanceLogs(
        localDateYyyyMmDd: targetDate,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        attendanceLogs: HrSectionState(
          data: res.data,
          status: HrLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
          endpointUnavailable: res.endpointUnavailable,
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is HrStaffApiException ? e.message : e.toString();
      state = state.copyWith(
        attendanceLogs: state.attendanceLogs.copyWith(
          status: HrLoadStatus.error,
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
        status: HrLoadStatus.loading,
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
        claims: HrSectionState(
          data: result,
          status: HrLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is HrStaffApiException ? e.message : e.toString();
      state = state.copyWith(
        claims: state.claims.copyWith(
          status: HrLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  // ==================== MUTATIONS ====================

  Future<void> createEmployee(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final account = _effectiveAccountEmail;
      final branch = _effectiveBranchId;
      final access = subscriptionAccess;
      Future<void> submit() async {
        await _repo.createEmployee(
        payload,
        accountEmail: account,
        branchId: branch,
      );
      }
      if (access == null) {
        await submit();
      } else {
        await access.create(
          BusinessQuota.employees,
          (_) async => (await _repo.getEmployees(
          accountEmail: account,
          branchId: allShowroomsForSubscriptionUsage,
        )).length,
          submit,
        );
      }
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchEmployees(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> updateEmployee(
    String employeeId,
    Map<String, dynamic> payload,
  ) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.updateEmployee(
        employeeId,
        payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchEmployees(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deleteEmployee(String employeeId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.deleteEmployee(
        employeeId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchEmployees(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> submitPerformanceReview({
    required String employeeId,
    required double rating,
    required String reviewNotes,
    double? kpiScore,
    String? reviewPeriod,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.updateEmployeePerformance(
        employeeId: employeeId,
        rating: rating,
        reviewNotes: reviewNotes,
        kpiScore: kpiScore,
        reviewPeriod: reviewPeriod,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchEmployees(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> updateRosterAndLeaves({
    required String employeeId,
    required Map<String, dynamic> payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.updateRosterOrEmployee(
        employeeId: employeeId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchEmployees(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> punchAttendance({
    required String employeeId,
    required String type,
    DateTime? timestamp,
  }) async {
    state = state.copyWith(isSubmitting: true);
    final ts = (timestamp ?? DateTime.now()).toUtc().toIso8601String();
    final empIdVal = int.tryParse(employeeId.trim()) ?? employeeId.trim();
    try {
      await _repo.punchAttendance(
        {
          'employee_id': empIdVal,
          'type': type,
          'timestamp': ts,
        },
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await _fetchAttendanceLogs(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> createClaim(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.createClaim(
        payload,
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
    if (state.isClaimProcessing(claimId)) return;
    state = state.copyWith(
      isSubmitting: true,
      processingClaimIds: {...state.processingClaimIds, claimId},
    );
    try {
      await _repo.approveClaim(
        claimId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      final nextSet = {...state.processingClaimIds}..remove(claimId);
      state = state.copyWith(isSubmitting: false, processingClaimIds: nextSet);
      await _fetchClaims(force: true);
    } catch (_) {
      if (mounted) {
        final nextSet = {...state.processingClaimIds}..remove(claimId);
        state = state.copyWith(isSubmitting: false, processingClaimIds: nextSet);
      }
      rethrow;
    }
  }

  Future<void> rejectClaim(String claimId, {String? reason}) async {
    if (state.isClaimProcessing(claimId)) return;
    state = state.copyWith(
      isSubmitting: true,
      processingClaimIds: {...state.processingClaimIds, claimId},
    );
    try {
      await _repo.rejectClaim(
        claimId,
        reason: reason,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      final nextSet = {...state.processingClaimIds}..remove(claimId);
      state = state.copyWith(isSubmitting: false, processingClaimIds: nextSet);
      await _fetchClaims(force: true);
    } catch (_) {
      if (mounted) {
        final nextSet = {...state.processingClaimIds}..remove(claimId);
        state = state.copyWith(isSubmitting: false, processingClaimIds: nextSet);
      }
      rethrow;
    }
  }

  Future<void> payClaim(
    String claimId, {
    String paymentMode = 'Bank Transfer',
  }) async {
    if (state.isClaimProcessing(claimId)) return;
    state = state.copyWith(
      isSubmitting: true,
      processingClaimIds: {...state.processingClaimIds, claimId},
    );
    try {
      await _repo.payClaim(
        claimId,
        paymentMode: paymentMode,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      final nextSet = {...state.processingClaimIds}..remove(claimId);
      state = state.copyWith(isSubmitting: false, processingClaimIds: nextSet);
      await _fetchClaims(force: true);
    } catch (_) {
      if (mounted) {
        final nextSet = {...state.processingClaimIds}..remove(claimId);
        state = state.copyWith(isSubmitting: false, processingClaimIds: nextSet);
      }
      rethrow;
    }
  }

  Future<void> deleteClaim(String claimId) async {
    if (state.isClaimProcessing(claimId)) return;
    state = state.copyWith(
      isSubmitting: true,
      processingClaimIds: {...state.processingClaimIds, claimId},
    );
    try {
      await _repo.deleteClaim(
        claimId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      final nextSet = {...state.processingClaimIds}..remove(claimId);
      state = state.copyWith(isSubmitting: false, processingClaimIds: nextSet);
      await _fetchClaims(force: true);
    } catch (_) {
      if (mounted) {
        final nextSet = {...state.processingClaimIds}..remove(claimId);
        state = state.copyWith(isSubmitting: false, processingClaimIds: nextSet);
      }
      rethrow;
    }
  }
}

final hrStaffApiServiceProvider = Provider<HrStaffApiService>((ref) {
  return HrStaffApiService();
});

final hrStaffRepositoryProvider = Provider<HrStaffRepository>((ref) {
  final api = ref.watch(hrStaffApiServiceProvider);
  return HrStaffRepository(apiService: api);
});

String _normalizeHrAccountKey(dynamic account) {
  final email = account.email.toString().trim().toLowerCase();
  if (email.isNotEmpty) return email;
  final id = account.id.toString().trim().toLowerCase();
  return id == 'loading' ? '' : id;
}

final hrStaffStateProvider =
    StateNotifierProvider<HrStaffStateNotifier, HrStaffState>((ref) {
  final repo = ref.watch(hrStaffRepositoryProvider);
  final activeAccount = ref.read(activeAccountProvider);
  final branchScope = ref.read(selectedShowroomScopeProvider);

  final notifier = HrStaffStateNotifier(
    subscriptionAccess: ref.read(subscriptionAccessProvider),
    repository: repo,
    accountKey: _normalizeHrAccountKey(activeAccount),
    branchScope: branchScope,
  );

  ref.listen<dynamic>(activeAccountProvider, (prev, next) {
    final currentBranch = ref.read(selectedShowroomScopeProvider);
    notifier.updateContext(
      accountKey: _normalizeHrAccountKey(next),
      branchScope: currentBranch,
    );
  });

  ref.listen<String>(selectedShowroomScopeProvider, (prev, nextBranch) {
    final currentAcc = ref.read(activeAccountProvider);
    notifier.updateContext(
      accountKey: _normalizeHrAccountKey(currentAcc),
      branchScope: nextBranch,
    );
  });

  return notifier;
});

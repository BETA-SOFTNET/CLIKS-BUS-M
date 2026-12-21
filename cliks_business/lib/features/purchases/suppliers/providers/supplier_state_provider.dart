import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/providers/subscription_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/token_service.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/supplier_models.dart';
import '../repositories/supplier_repository.dart';
import '../services/supplier_api_service.dart';

enum SupplierLoadStatus { idle, loading, loaded, error }

class SupplierResourceState<T> {
  final T data;
  final SupplierLoadStatus status;
  final String? error;
  final DateTime? lastFetchedAt;

  const SupplierResourceState({
    required this.data,
    this.status = SupplierLoadStatus.idle,
    this.error,
    this.lastFetchedAt,
  });

  bool get isLoading => status == SupplierLoadStatus.loading;
  bool get isLoaded => status == SupplierLoadStatus.loaded;
  bool get hasError => status == SupplierLoadStatus.error && error != null;

  bool isStale([Duration ttl = const Duration(minutes: 2)]) {
    if (lastFetchedAt == null) return true;
    return DateTime.now().difference(lastFetchedAt!) > ttl;
  }

  SupplierResourceState<T> copyWith({
    T? data,
    SupplierLoadStatus? status,
    String? error,
    bool clearError = false,
    DateTime? lastFetchedAt,
  }) {
    return SupplierResourceState<T>(
      data: data ?? this.data,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
    );
  }
}

class SupplierProcurementShare {
  final String supplierId;
  final String supplierName;
  final double totalBought;
  final double shareRatio;

  const SupplierProcurementShare({
    required this.supplierId,
    required this.supplierName,
    required this.totalBought,
    required this.shareRatio,
  });
}

class SupplierState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isSubmitting;
  final String selectedLedgerSupplierId;
  final int ledgerRequestSeq;
  final String selectedChatSupplierId;
  final SupplierResourceState<List<SupplierRecord>> suppliers;
  final SupplierResourceState<SupplierLedgerResponse?> ledger;
  final SupplierResourceState<List<SupplierPurchaseRecord>> purchases;
  final SupplierResourceState<List<SupplierChatMessageModel>> chats;
  final List<SupplierReminderLogEntry> reminderLog;

  const SupplierState({
    this.accountKey = '',
    this.branchScope = '',
    this.generation = 0,
    this.isSubmitting = false,
    this.selectedLedgerSupplierId = '',
    this.ledgerRequestSeq = 0,
    this.selectedChatSupplierId = '',
    this.suppliers = const SupplierResourceState(data: []),
    this.ledger = const SupplierResourceState(data: null),
    this.purchases = const SupplierResourceState(data: []),
    this.chats = const SupplierResourceState(data: []),
    this.reminderLog = const [],
  });

  factory SupplierState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return SupplierState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
    );
  }

  SupplierRecord? get selectedLedgerSupplier {
    if (selectedLedgerSupplierId.isEmpty) return null;
    for (final s in suppliers.data) {
      if (s.id == selectedLedgerSupplierId) return s;
    }
    return null;
  }

  double get outstandingPayables =>
      suppliers.data.fold<double>(0.0, (sum, s) => sum + s.payableDueAmount);

  double get advanceOutflows =>
      suppliers.data.fold<double>(0.0, (sum, s) => sum + s.advanceOutflowAmount);

  double get totalProcuredValue {
    if (purchases.data.isNotEmpty) {
      return purchases.data.fold<double>(0.0, (sum, p) => sum + p.grandTotal);
    }
    return suppliers.data.fold<double>(0.0, (sum, s) => sum + s.totalProcured);
  }

  int get registeredSuppliersCount => suppliers.data.length;

  /// Aging buckets strictly derived from unpaid non-cancelled purchase due dates.
  SupplierAgingSummary get agingSummary {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var b0To30 = 0.0;
    var b31To60 = 0.0;
    var b61Plus = 0.0;

    for (final p in purchases.data) {
      if (p.isCancelled || p.outstandingAmount <= 0 || p.dueDate.isEmpty) continue;
      final due = DateTime.tryParse(p.dueDate);
      if (due == null) continue;
      final dueDay = DateTime(due.year, due.month, due.day);
      final daysOverdue = today.difference(dueDay).inDays;
      if (daysOverdue <= 0) continue; // Future-due / due today not overdue
      if (daysOverdue <= 30) {
        b0To30 += p.outstandingAmount;
      } else if (daysOverdue <= 60) {
        b31To60 += p.outstandingAmount;
      } else {
        b61Plus += p.outstandingAmount;
      }
    }
    return SupplierAgingSummary(
      bucket0To30: b0To30,
      bucket31To60: b31To60,
      bucket61Plus: b61Plus,
    );
  }

  List<SupplierProcurementShare> get procurementShares {
    final total = totalProcuredValue;
    final bySupplier = <String, ({String id, String name, double amount})>{};

    if (purchases.data.isNotEmpty) {
      for (final p in purchases.data) {
        final key = p.supplierId.isNotEmpty
            ? p.supplierId
            : p.supplierName.trim().toLowerCase();
        if (key.isEmpty) continue;
        final existing = bySupplier[key];
        final name = p.supplierName.isNotEmpty
            ? p.supplierName
            : (existing?.name ?? 'Supplier');
        bySupplier[key] = (
          id: p.supplierId.isNotEmpty ? p.supplierId : (existing?.id ?? key),
          name: name,
          amount: (existing?.amount ?? 0.0) + p.grandTotal,
        );
      }
    } else {
      for (final s in suppliers.data) {
        if (s.totalProcured <= 0) continue;
        bySupplier[s.id] = (id: s.id, name: s.name, amount: s.totalProcured);
      }
    }

    final list = bySupplier.values
        .map(
          (entry) => SupplierProcurementShare(
            supplierId: entry.id,
            supplierName: entry.name,
            totalBought: entry.amount,
            shareRatio: total > 0 ? (entry.amount / total).clamp(0.0, 1.0) : 0.0,
          ),
        )
        .toList()
      ..sort((a, b) => b.totalBought.compareTo(a.totalBought));
    return list;
  }

  SupplierState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isSubmitting,
    String? selectedLedgerSupplierId,
    int? ledgerRequestSeq,
    String? selectedChatSupplierId,
    SupplierResourceState<List<SupplierRecord>>? suppliers,
    SupplierResourceState<SupplierLedgerResponse?>? ledger,
    SupplierResourceState<List<SupplierPurchaseRecord>>? purchases,
    SupplierResourceState<List<SupplierChatMessageModel>>? chats,
    List<SupplierReminderLogEntry>? reminderLog,
  }) {
    return SupplierState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      selectedLedgerSupplierId:
          selectedLedgerSupplierId ?? this.selectedLedgerSupplierId,
      ledgerRequestSeq: ledgerRequestSeq ?? this.ledgerRequestSeq,
      selectedChatSupplierId: selectedChatSupplierId ?? this.selectedChatSupplierId,
      suppliers: suppliers ?? this.suppliers,
      ledger: ledger ?? this.ledger,
      purchases: purchases ?? this.purchases,
      chats: chats ?? this.chats,
      reminderLog: reminderLog ?? this.reminderLog,
    );
  }
}

final supplierApiServiceProvider = Provider<SupplierApiService>(
  (ref) => SupplierApiService(),
);

final supplierRepositoryProvider = Provider<SupplierRepository>(
  (ref) => SupplierRepository(apiService: ref.watch(supplierApiServiceProvider)),
);

class SupplierStateNotifier extends StateNotifier<SupplierState> {
  final Ref _ref;
  final SupplierRepository _repo;
  bool _initialized = false;

  SupplierStateNotifier(this._ref, this._repo) : super(const SupplierState()) {
    _initAccountAndBranchListener();
  }

  String? get _effectiveAccountEmail {
    final k = state.accountKey.trim().toLowerCase();
    return k.isEmpty ? null : k;
  }

  String? get _effectiveBranchId {
    final b = state.branchScope.trim();
    if (b.isEmpty || b.toLowerCase().startsWith('all') || b == '__ALL__') return null;
    return b;
  }

  void _initAccountAndBranchListener() {
    String? activeEmail;
    try {
      activeEmail = _ref.read(activeAccountProvider).email;
    } catch (_) {}
    String branchId = '';
    try {
      branchId = _ref.read(selectedShowroomScopeProvider) ?? '';
    } catch (_) {}

    _onContextChanged(accountKey: activeEmail ?? '', branchScope: branchId);

    if ((activeEmail ?? '').isEmpty) {
      TokenService.getUserEmail().then((savedEmail) {
        if (!mounted) return;
        final email = (savedEmail ?? '').trim().toLowerCase();
        if (email.isNotEmpty && state.accountKey.isEmpty) {
          _onContextChanged(accountKey: email, branchScope: state.branchScope);
        }
      });
    }

    _ref.listen<AccountModel?>(activeAccountProvider, (prev, next) {
      _onContextChanged(accountKey: next?.email ?? '', branchScope: state.branchScope);
    });

    _ref.listen<String?>(selectedShowroomScopeProvider, (prev, next) {
      _onContextChanged(accountKey: state.accountKey, branchScope: next ?? '');
    });
  }

  void _onContextChanged({
    required String accountKey,
    required String branchScope,
  }) {
    final normAcct = accountKey.trim().toLowerCase();
    final normBranch = branchScope.trim();
    if (normAcct == state.accountKey && normBranch == state.branchScope) return;
    state = SupplierState.fresh(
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
      fetchSuppliers(force: true),
      fetchPurchasesForAging(force: true),
    ]);
    if (state.selectedLedgerSupplierId.isNotEmpty) {
      await fetchSupplierLedger(state.selectedLedgerSupplierId, force: true);
    }
  }

  Future<void> fetchSuppliers({bool force = false}) async {
    if (!force && state.suppliers.isLoading) return;
    if (!force && state.suppliers.isLoaded && !state.suppliers.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      suppliers: state.suppliers.copyWith(
        status: SupplierLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final result = await _repo.getSuppliers(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      final selectedId = state.selectedLedgerSupplierId;
      final selectedStillExists =
          selectedId.isNotEmpty && result.any((s) => s.id == selectedId);
      state = state.copyWith(
        selectedLedgerSupplierId: selectedStillExists ? selectedId : '',
        ledger: selectedStillExists
            ? state.ledger
            : const SupplierResourceState(data: null),
        suppliers: SupplierResourceState(
          data: result,
          status: SupplierLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is SupplierApiException ? e.message : e.toString();
      state = state.copyWith(
        suppliers: state.suppliers.copyWith(
          status: SupplierLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> fetchPurchasesForAging({bool force = false}) async {
    if (!force && state.purchases.isLoading) return;
    if (!force && state.purchases.isLoaded && !state.purchases.isStale()) return;
    final gen = state.generation;
    state = state.copyWith(
      purchases: state.purchases.copyWith(
        status: SupplierLoadStatus.loading,
        clearError: true,
      ),
    );
    try {
      final result = await _repo.getPurchasesForAging(
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      state = state.copyWith(
        purchases: SupplierResourceState(
          data: result,
          status: SupplierLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is SupplierApiException ? e.message : e.toString();
      state = state.copyWith(
        purchases: state.purchases.copyWith(
          status: SupplierLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> selectLedgerSupplier(String supplierId, {bool force = false}) async {
    if (supplierId.trim().isEmpty) return;
    await fetchSupplierLedger(supplierId.trim(), force: force);
  }

  Future<void> fetchSupplierLedger(String supplierId, {bool force = true}) async {
    final trimmed = supplierId.trim();
    if (trimmed.isEmpty) return;
    final gen = state.generation;
    final seq = state.ledgerRequestSeq + 1;
    final switchingSupplier = state.selectedLedgerSupplierId != trimmed;

    state = state.copyWith(
      selectedLedgerSupplierId: trimmed,
      ledgerRequestSeq: seq,
      ledger: SupplierResourceState(
        data: switchingSupplier ? null : state.ledger.data,
        status: SupplierLoadStatus.loading,
      ),
    );
    try {
      final result = await _repo.getSupplierLedger(
        supplierId: trimmed,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      // Prevent stale response from an earlier supplier from overwriting current selection.
      if (state.selectedLedgerSupplierId != trimmed || state.ledgerRequestSeq != seq) {
        return;
      }
      state = state.copyWith(
        ledger: SupplierResourceState(
          data: result,
          status: SupplierLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      if (state.selectedLedgerSupplierId != trimmed || state.ledgerRequestSeq != seq) {
        return;
      }
      final msg = e is SupplierApiException ? e.message : e.toString();
      state = state.copyWith(
        ledger: SupplierResourceState(
          data: null,
          status: SupplierLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  // ── Mutations ──

  Future<SupplierRecord> createSupplier(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _ref.read(subscriptionAccessProvider).requireTier(BusinessTier.starter, 'Supplier creation');
      final created = await _repo.createSupplier(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return created;
      state = state.copyWith(isSubmitting: false);
      await fetchSuppliers(force: true);
      return created;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<SupplierRecord> updateSupplier({
    required String supplierId,
    required Map<String, dynamic> payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final updated = await _repo.updateSupplier(
        supplierId: supplierId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return updated;
      state = state.copyWith(isSubmitting: false);
      await fetchSuppliers(force: true);
      if (state.selectedLedgerSupplierId == supplierId) {
        await fetchSupplierLedger(supplierId, force: true);
      }
      return updated;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deleteSupplier(String supplierId) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.deleteSupplier(
        supplierId: supplierId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      final clearSelected = state.selectedLedgerSupplierId == supplierId;
      state = state.copyWith(
        isSubmitting: false,
        selectedLedgerSupplierId: clearSelected ? '' : state.selectedLedgerSupplierId,
        ledger: clearSelected ? const SupplierResourceState(data: null) : state.ledger,
      );
      await fetchSuppliers(force: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> recordSupplierPayment({
    required String supplierId,
    required Map<String, dynamic> payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.recordSupplierPayment(
        supplierId: supplierId,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await Future.wait([
        fetchSuppliers(force: true),
        fetchPurchasesForAging(force: true),
        if (state.selectedLedgerSupplierId == supplierId)
          fetchSupplierLedger(supplierId, force: true),
      ]);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<GstinVerificationResult> verifyGstin(String gstin) async {
    return _repo.verifyGstin(
      gstin: gstin,
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
  }

  Future<SupplierImportResult> importSuppliers(Map<String, dynamic> payload) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final result = await _repo.importSuppliers(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return result;
      state = state.copyWith(isSubmitting: false);
      await fetchSuppliers(force: true);
      return result;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<String> exportSuppliers() async {
    return _repo.exportSuppliers(
      accountEmail: _effectiveAccountEmail,
      branchId: _effectiveBranchId,
    );
  }

  Future<void> fetchSupplierChats(String supplierId) async {
    final gen = state.generation;
    state = state.copyWith(
      selectedChatSupplierId: supplierId,
      chats: const SupplierResourceState(
        data: [],
        status: SupplierLoadStatus.loading,
      ),
    );
    try {
      final result = await _repo.getSupplierChats(
        supplierId: supplierId,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted || gen != state.generation) return;
      if (state.selectedChatSupplierId != supplierId) return;
      state = state.copyWith(
        chats: SupplierResourceState(
          data: result,
          status: SupplierLoadStatus.loaded,
          lastFetchedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!mounted || gen != state.generation) return;
      final msg = e is SupplierApiException ? e.message : e.toString();
      state = state.copyWith(
        chats: SupplierResourceState(
          data: const [],
          status: SupplierLoadStatus.error,
          error: msg,
        ),
      );
    }
  }

  Future<void> sendSupplierChat({
    required String supplierId,
    required String message,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.sendSupplierChat(
        supplierId: supplierId,
        payload: {'message': message},
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      state = state.copyWith(isSubmitting: false);
      await fetchSupplierChats(supplierId);
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> triggerBalanceAlert({
    required SupplierRecord supplier,
    String channel = 'default',
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.triggerBalanceAlert(
        supplierId: supplier.id,
        payload: {'channel': channel},
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      final entry = SupplierReminderLogEntry(
        supplierId: supplier.id,
        supplierName: supplier.name,
        channel: channel == 'whatsapp' ? 'WhatsApp' : 'Balance Alert',
        status: 'Dispatched',
        timestamp: DateTime.now().toIso8601String(),
        balanceAmount: supplier.payableDueAmount,
        message: 'Alert dispatched to ${supplier.name}',
      );
      state = state.copyWith(
        isSubmitting: false,
        reminderLog: [entry, ...state.reminderLog],
      );
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<dynamic> dispatchAutoReminders({
    SupplierRecord? supplier,
    Map<String, dynamic>? payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      final res = await _repo.dispatchAutoReminders(
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return res;
      final entry = SupplierReminderLogEntry(
        supplierId: supplier?.id ?? 'all',
        supplierName: supplier?.name ?? 'All Overdue Suppliers',
        channel: 'Auto-Reminders',
        status: 'Dispatched',
        timestamp: DateTime.now().toIso8601String(),
        balanceAmount: supplier?.payableDueAmount ?? state.outstandingPayables,
        message: 'Dispatched via POST /suppliers/auto-reminders',
      );
      state = state.copyWith(
        isSubmitting: false,
        reminderLog: [entry, ...state.reminderLog],
      );
      return res;
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> sendEmailReminder({
    required SupplierRecord supplier,
    Map<String, dynamic>? payload,
  }) async {
    state = state.copyWith(isSubmitting: true);
    try {
      await _repo.sendEmailReminder(
        supplierId: supplier.id,
        payload: payload,
        accountEmail: _effectiveAccountEmail,
        branchId: _effectiveBranchId,
      );
      if (!mounted) return;
      final entry = SupplierReminderLogEntry(
        supplierId: supplier.id,
        supplierName: supplier.name,
        channel: 'Email',
        status: 'Dispatched',
        timestamp: DateTime.now().toIso8601String(),
        balanceAmount: supplier.payableDueAmount,
        message: 'Email reminder dispatched to ${supplier.email}',
      );
      state = state.copyWith(
        isSubmitting: false,
        reminderLog: [entry, ...state.reminderLog],
      );
    } catch (_) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }
}

final supplierStateProvider =
    StateNotifierProvider<SupplierStateNotifier, SupplierState>(
  (ref) => SupplierStateNotifier(
    ref,
    ref.watch(supplierRepositoryProvider),
  ),
);

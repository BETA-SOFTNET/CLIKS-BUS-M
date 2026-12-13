import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/loyalty_models.dart';
import '../repositories/loyalty_repository.dart';
import '../services/loyalty_api_service.dart';

final loyaltyApiServiceProvider = Provider<LoyaltyApiService>((ref) {
  return LoyaltyApiService();
});

final loyaltyRepositoryProvider = Provider<LoyaltyRepository>((ref) {
  return LoyaltyRepository(api: ref.watch(loyaltyApiServiceProvider));
});

@immutable
class LoyaltyState {
  final String accountKey;
  final String? branchId;

  final LoyaltyProgramSettingsModel? settings;
  final LoyaltyStatsModel? stats;
  final List<LoyaltyCustomerModel> customers;
  final List<LoyaltyTransactionModel> transactions;

  final bool isLoadingSettings;
  final bool isLoadingStats;
  final bool isLoadingCustomers;
  final bool isLoadingTransactions;
  final bool isSavingSettings;
  final Set<String> busyCustomerIds;

  final String? settingsError;
  final String? statsError;
  final String? customersError;
  final String? transactionsError;

  final String customerSearchQuery;
  final String selectedTierFilter;
  final String? selectedTransactionCustomerId;

  const LoyaltyState({
    this.accountKey = '',
    this.branchId,
    this.settings,
    this.stats,
    this.customers = const [],
    this.transactions = const [],
    this.isLoadingSettings = false,
    this.isLoadingStats = false,
    this.isLoadingCustomers = false,
    this.isLoadingTransactions = false,
    this.isSavingSettings = false,
    this.busyCustomerIds = const {},
    this.settingsError,
    this.statsError,
    this.customersError,
    this.transactionsError,
    this.customerSearchQuery = '',
    this.selectedTierFilter = 'All VIP Tiers',
    this.selectedTransactionCustomerId,
  });

  int get totalActivePoints =>
      customers.fold<int>(0, (sum, c) => sum + c.pointsBalance);

  double get pointValueCurrency => settings?.pointValueCurrency ?? 0.0;

  double get outstandingLiability => totalActivePoints * pointValueCurrency;

  int get activeMembersCount =>
      customers.where((c) => c.pointsBalance > 0).length;

  List<String> get availableTiers {
    final set = <String>{'All VIP Tiers'};
    for (final c in customers) {
      final t = c.tier.trim();
      if (t.isNotEmpty) set.add(t);
    }
    return set.toList();
  }

  List<LoyaltyCustomerModel> get filteredCustomers {
    final q = customerSearchQuery.trim().toLowerCase();
    final tFilter = selectedTierFilter.trim().toLowerCase();
    return customers.where((c) {
      if (tFilter.isNotEmpty && tFilter != 'all vip tiers') {
        if (!c.tier.trim().toLowerCase().contains(tFilter)) return false;
      }
      if (q.isNotEmpty) {
        final inName = c.name.toLowerCase().contains(q);
        final inPhone = c.phone.toLowerCase().contains(q);
        final inEmail = c.email.toLowerCase().contains(q);
        final inId = c.customerId.toLowerCase().contains(q);
        if (!inName && !inPhone && !inEmail && !inId) return false;
      }
      return true;
    }).toList();
  }

  LoyaltyState copyWith({
    String? accountKey,
    String? branchId,
    bool clearBranchId = false,
    LoyaltyProgramSettingsModel? settings,
    LoyaltyStatsModel? stats,
    List<LoyaltyCustomerModel>? customers,
    List<LoyaltyTransactionModel>? transactions,
    bool? isLoadingSettings,
    bool? isLoadingStats,
    bool? isLoadingCustomers,
    bool? isLoadingTransactions,
    bool? isSavingSettings,
    Set<String>? busyCustomerIds,
    String? settingsError,
    bool clearSettingsError = false,
    String? statsError,
    bool clearStatsError = false,
    String? customersError,
    bool clearCustomersError = false,
    String? transactionsError,
    bool clearTransactionsError = false,
    String? customerSearchQuery,
    String? selectedTierFilter,
    String? selectedTransactionCustomerId,
    bool clearSelectedTransactionCustomerId = false,
  }) {
    return LoyaltyState(
      accountKey: accountKey ?? this.accountKey,
      branchId: clearBranchId ? null : (branchId ?? this.branchId),
      settings: settings ?? this.settings,
      stats: stats ?? this.stats,
      customers: customers ?? this.customers,
      transactions: transactions ?? this.transactions,
      isLoadingSettings: isLoadingSettings ?? this.isLoadingSettings,
      isLoadingStats: isLoadingStats ?? this.isLoadingStats,
      isLoadingCustomers: isLoadingCustomers ?? this.isLoadingCustomers,
      isLoadingTransactions:
          isLoadingTransactions ?? this.isLoadingTransactions,
      isSavingSettings: isSavingSettings ?? this.isSavingSettings,
      busyCustomerIds: busyCustomerIds ?? this.busyCustomerIds,
      settingsError:
          clearSettingsError ? null : (settingsError ?? this.settingsError),
      statsError: clearStatsError ? null : (statsError ?? this.statsError),
      customersError:
          clearCustomersError ? null : (customersError ?? this.customersError),
      transactionsError: clearTransactionsError
          ? null
          : (transactionsError ?? this.transactionsError),
      customerSearchQuery: customerSearchQuery ?? this.customerSearchQuery,
      selectedTierFilter: selectedTierFilter ?? this.selectedTierFilter,
      selectedTransactionCustomerId: clearSelectedTransactionCustomerId
          ? null
          : (selectedTransactionCustomerId ?? this.selectedTransactionCustomerId),
    );
  }
}

class LoyaltyStateNotifier extends StateNotifier<LoyaltyState> {
  final Ref _ref;
  final LoyaltyRepository _repo;
  int _generation = 0;

  LoyaltyStateNotifier(this._ref, this._repo)
      : super(
          LoyaltyState(
            accountKey: _normEmail(_ref.read(activeAccountProvider).email),
            branchId: LoyaltyApiService.sanitizeBranchId(
              _ref.read(selectedShowroomScopeProvider),
            ),
          ),
        ) {
    _ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
      final p = _normEmail(prev?.email);
      final n = _normEmail(next.email);
      if (p != n) {
        _handleContextSwitch(
          accountKey: n,
          branchId: LoyaltyApiService.sanitizeBranchId(
            _ref.read(selectedShowroomScopeProvider),
          ),
        );
      }
    });

    _ref.listen<String?>(selectedShowroomScopeProvider, (prev, next) {
      final p = LoyaltyApiService.sanitizeBranchId(prev);
      final n = LoyaltyApiService.sanitizeBranchId(next);
      if (p != n) {
        _handleContextSwitch(
          accountKey: _normEmail(_ref.read(activeAccountProvider).email),
          branchId: n,
        );
      }
    });

    Future.microtask(() {
      if (mounted) loadAll();
    });
  }

  static String _normEmail(String? email) => (email ?? '').trim().toLowerCase();

  void _handleContextSwitch({
    required String accountKey,
    required String? branchId,
  }) {
    if (!mounted) return;
    _generation++;
    state = LoyaltyState(
      accountKey: accountKey,
      branchId: branchId,
      isLoadingSettings: true,
      isLoadingStats: true,
      isLoadingCustomers: true,
      isLoadingTransactions: true,
    );
    loadAll();
  }

  Future<void> loadAll() async {
    await Future.wait([
      loadSettings(),
      loadStats(),
      loadCustomers(),
      loadTransactions(),
    ]);
  }

  Future<void> loadSettings() async {
    if (!mounted) return;
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = LoyaltyApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
    state = state.copyWith(isLoadingSettings: true, clearSettingsError: true);
    try {
      final s = await _repo.fetchProgramSettings(
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        settings: s,
        isLoadingSettings: false,
        clearSettingsError: true,
      );
    } on LoyaltyApiException catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(isLoadingSettings: false, settingsError: e.message);
    } catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoadingSettings: false,
        settingsError: 'Unable to load program settings: $e',
      );
    }
  }

  Future<void> loadStats() async {
    if (!mounted) return;
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = LoyaltyApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
    state = state.copyWith(isLoadingStats: true, clearStatsError: true);
    try {
      final stats = await _repo.fetchStats(
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        stats: stats,
        isLoadingStats: false,
        clearStatsError: true,
      );
    } on LoyaltyApiException catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(isLoadingStats: false, statsError: e.message);
    } catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoadingStats: false,
        statsError: 'Unable to load loyalty stats: $e',
      );
    }
  }

  Future<void> loadCustomers() async {
    if (!mounted) return;
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = LoyaltyApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
    state = state.copyWith(isLoadingCustomers: true, clearCustomersError: true);
    try {
      final list = await _repo.fetchAllCustomers(
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        customers: list,
        isLoadingCustomers: false,
        clearCustomersError: true,
      );
    } on LoyaltyApiException catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(isLoadingCustomers: false, customersError: e.message);
    } catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoadingCustomers: false,
        customersError: 'Unable to load loyalty customers: $e',
      );
    }
  }

  Future<void> loadTransactions({String? customerId}) async {
    if (!mounted) return;
    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = LoyaltyApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );
    final targetCust = customerId ?? state.selectedTransactionCustomerId;

    state = state.copyWith(
      isLoadingTransactions: true,
      clearTransactionsError: true,
    );
    try {
      final tx = await _repo.fetchTransactions(
        accountEmail: accountKey,
        branchId: branchId,
        customerId: targetCust,
      );
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        transactions: tx,
        isLoadingTransactions: false,
        clearTransactionsError: true,
      );
    } on LoyaltyApiException catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoadingTransactions: false,
        transactionsError: e.message,
      );
    } catch (e) {
      if (!mounted || _generation != gen) return;
      state = state.copyWith(
        isLoadingTransactions: false,
        transactionsError: 'Unable to load loyalty transactions: $e',
      );
    }
  }

  Future<LoyaltyProgramSettingsModel> saveSettings(
    LoyaltyProgramSettingsModel draft,
  ) async {
    if (state.isSavingSettings) {
      throw const LoyaltyApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_SAVE',
        message: 'Program settings update is already in progress.',
      );
    }
    if (draft.customProgramName.trim().isEmpty) {
      throw const LoyaltyApiException(
        statusCode: 400,
        errorCode: 'INVALID_PROGRAM_NAME',
        message: 'Program display name cannot be empty.',
      );
    }
    if (draft.loyaltyRsPer1Point <= 0) {
      throw const LoyaltyApiException(
        statusCode: 400,
        errorCode: 'INVALID_EARNING_RATE',
        message: 'Amount to spend per point must be greater than zero.',
      );
    }
    if (draft.pointValueCurrency < 0 ||
        draft.minPointsToRedeem < 0 ||
        draft.maxPointsPerOrder < 0 ||
        draft.loyaltyMaxClaimPercent < 0 ||
        draft.loyaltyMaxClaimPercent > 100 ||
        draft.birthdayBonusPoints < 0) {
      throw const LoyaltyApiException(
        statusCode: 400,
        errorCode: 'INVALID_SETTINGS_VALUE',
        message: 'Please enter valid non-negative loyalty rule values (claim % 0-100).',
      );
    }

    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = LoyaltyApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(isSavingSettings: true, clearSettingsError: true);
    try {
      await _repo.updateProgramSettings(
        settings: draft,
        accountEmail: accountKey,
        branchId: branchId,
      );
      final verified = await _repo.fetchProgramSettings(
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return verified;
      state = state.copyWith(
        settings: verified,
        isSavingSettings: false,
        clearSettingsError: true,
      );
      await loadStats();
      return verified;
    } catch (e) {
      if (mounted && _generation == gen) {
        state = state.copyWith(isSavingSettings: false);
      }
      rethrow;
    }
  }

  Future<int> adjustCustomerPoints({
    required LoyaltyCustomerModel customer,
    required int points,
    required String type,
    required String reason,
  }) async {
    if (points <= 0) {
      throw const LoyaltyApiException(
        statusCode: 400,
        errorCode: 'INVALID_POINTS',
        message: 'Enter a valid positive points amount.',
      );
    }
    if (reason.trim().isEmpty) {
      throw const LoyaltyApiException(
        statusCode: 400,
        errorCode: 'MISSING_REASON',
        message: 'Please enter a reason for this adjustment.',
      );
    }
    if (type == 'debit' && points > customer.pointsBalance) {
      throw LoyaltyApiException(
        statusCode: 400,
        errorCode: 'INSUFFICIENT_BALANCE',
        message:
            'Cannot debit $points pts; customer balance is ${customer.pointsBalance} pts.',
      );
    }
    if (state.busyCustomerIds.contains(customer.customerId)) {
      throw const LoyaltyApiException(
        statusCode: 409,
        errorCode: 'DUPLICATE_ADJUST',
        message: 'Points adjustment is already in progress for this customer.',
      );
    }

    final gen = _generation;
    final accountKey = _normEmail(_ref.read(activeAccountProvider).email);
    final branchId = LoyaltyApiService.sanitizeBranchId(
      _ref.read(selectedShowroomScopeProvider),
    );

    state = state.copyWith(
      busyCustomerIds: {...state.busyCustomerIds, customer.customerId},
    );
    try {
      final newBalance = await _repo.adjustCustomerPoints(
        customerId: customer.customerId,
        points: points,
        type: type,
        reason: reason.trim(),
        accountEmail: accountKey,
        branchId: branchId,
      );
      if (!mounted || _generation != gen) return newBalance;
      final nextBusy = Set<String>.from(state.busyCustomerIds)
        ..remove(customer.customerId);
      state = state.copyWith(busyCustomerIds: nextBusy);

      await Future.wait([
        loadCustomers(),
        loadTransactions(),
        loadStats(),
      ]);
      return newBalance;
    } catch (e) {
      if (mounted && _generation == gen) {
        final nextBusy = Set<String>.from(state.busyCustomerIds)
          ..remove(customer.customerId);
        state = state.copyWith(busyCustomerIds: nextBusy);
      }
      rethrow;
    }
  }

  void setCustomerSearch(String q) {
    state = state.copyWith(customerSearchQuery: q);
  }

  void setTierFilter(String tier) {
    state = state.copyWith(selectedTierFilter: tier);
  }

  void setTransactionCustomerFilter(String? customerId) {
    state = state.copyWith(
      selectedTransactionCustomerId: customerId,
      clearSelectedTransactionCustomerId:
          customerId == null || customerId.trim().isEmpty,
    );
    loadTransactions(customerId: customerId);
  }
}

final loyaltyStateProvider =
    StateNotifierProvider<LoyaltyStateNotifier, LoyaltyState>((ref) {
  return LoyaltyStateNotifier(ref, ref.watch(loyaltyRepositoryProvider));
});

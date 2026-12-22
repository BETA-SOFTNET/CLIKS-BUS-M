import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../data/account_provider.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/subscription_limits.dart';
import '../models/subscription_models.dart';
import '../repositories/subscription_repository.dart';
import '../services/cashfree_payment_service.dart';

const allShowroomsForSubscriptionUsage = 'All Showrooms';

typedef SubscriptionScope = (String accountEmail, String branchId);

final subscriptionRepositoryProvider =
    Provider.family<SubscriptionRepository, SubscriptionScope>((ref, scope) {
      return SubscriptionRepository(accountEmail: scope.$1, branchId: scope.$2);
    });

final subscriptionPaymentServiceProvider =
    Provider.family<CashfreePaymentService, SubscriptionScope>((ref, scope) {
      return CashfreePaymentService(
        repository: ref.watch(subscriptionRepositoryProvider(scope)),
      );
    });

final activeSubscriptionProvider =
    StateNotifierProvider.family<
      ActiveSubscriptionNotifier,
      AsyncValue<ActiveSubscription?>,
      SubscriptionScope
    >((ref, scope) {
      return ActiveSubscriptionNotifier(
        ref.watch(subscriptionRepositoryProvider(scope)),
      );
    });

class ActiveSubscriptionNotifier
    extends StateNotifier<AsyncValue<ActiveSubscription?>> {
  ActiveSubscriptionNotifier(this._repository) : super(const AsyncLoading()) {
    unawaited(reload());
  }

  final SubscriptionRepository _repository;
  int _revision = 0;

  late Future<void> ready;

  Future<void> reload() => ready = _reload();

  Future<void> _reload() async {
    final revision = ++_revision;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(_repository.getActiveSubscription);
    if (mounted && revision == _revision) state = result;
  }

  Future<void> refreshActivation(ActiveSubscription verified) async {
    final revision = _revision;
    final profile = await AsyncValue.guard(_repository.getActiveSubscription);
    final current = profile.valueOrNull;
    final expiresAt = current?.expiresAt;
    if (mounted &&
        revision == _revision &&
        current != null &&
        current.isCurrent &&
        current.tier.toLowerCase() == verified.tier.toLowerCase() &&
        expiresAt != null &&
        !expiresAt.isBefore(verified.expiresAt!)) {
      state = AsyncData(current);
    }
  }

  void applyActivation(ActiveSubscription subscription) {
    if (!mounted) return;
    // A verified purchase or trial response supersedes an in-flight profile read.
    _revision++;
    state = AsyncData(subscription);
  }
}

final currentSubscriptionScopeProvider = Provider<SubscriptionScope>((ref) {
  final email = ref.watch(
    activeAccountProvider.select((account) => account.email),
  );
  return (email.trim().toLowerCase(), ref.watch(selectedShowroomScopeProvider));
});

final trialConfigProvider = FutureProvider<TrialConfig>((ref) {
  final scope = ref.watch(currentSubscriptionScopeProvider);
  return ref.watch(subscriptionRepositoryProvider(scope)).getTrialConfig();
});

final currentSubscriptionLimitsProvider =
    Provider<AsyncValue<SubscriptionLimits>>((ref) {
      final scope = ref.watch(currentSubscriptionScopeProvider);
      return ref
          .watch(activeSubscriptionProvider(scope))
          .whenData(SubscriptionLimits.new);
    });

final subscriptionAccessProvider = Provider<SubscriptionAccess>(
  SubscriptionAccess.new,
);

class SubscriptionAccess {
  SubscriptionAccess(this._ref);

  final Ref _ref;
  final _pending = <(String, BusinessQuota)>{};

  Future<SubscriptionLimits> _limits(SubscriptionScope scope) async {
    final provider = activeSubscriptionProvider(scope);
    final notifier = _ref.read(provider.notifier);
    var value = _ref.read(provider);
    while (value.isLoading) {
      await notifier.ready;
      _ensureCurrentScope(scope);
      value = _ref.read(provider);
    }
    if (value.hasError) {
      throw const SubscriptionLimitException(
        'Could not check your subscription. Refresh your plan and try again.',
        showUpgrade: false,
      );
    }
    return SubscriptionLimits(value.valueOrNull);
  }

  void _ensureCurrentScope(SubscriptionScope scope) {
    if (_ref.read(currentSubscriptionScopeProvider) != scope) {
      throw const SubscriptionLimitException(
        'The active account or branch changed. Try again.',
        showUpgrade: false,
      );
    }
  }

  Future<void> requireTier(BusinessTier minimum, String feature) async {
    final scope = _ref.read(currentSubscriptionScopeProvider);
    final limits = await _limits(scope);
    _ensureCurrentScope(scope);
    if (!limits.tier.includes(minimum)) {
      throw SubscriptionLimitException(
        '$feature requires the ${minimum.label} or higher.',
      );
    }
  }

  Future<void> checkQuota(
    BusinessQuota quota, {
    Future<int> Function(SubscriptionLimits)? count,
  }) async {
    final scope = _ref.read(currentSubscriptionScopeProvider);
    final limits = await _limits(scope);
    _ensureCurrentScope(scope);
    final limit = limits.limit(quota);
    if (limit == 0 || (quota == BusinessQuota.warehouses && limit <= 1)) {
      throw SubscriptionLimitException(
        'Your plan does not include adding ${quota.label}.',
      );
    }
    if (count == null || limits.isUnlimited(quota)) return;
    final used = await count(limits);
    _ensureCurrentScope(scope);
    if (used >= limit) {
      throw SubscriptionLimitException(
        'Your plan allows up to $limit ${quota.label}.',
      );
    }
  }

  Future<T> consume<T>(
    BusinessQuota quota,
    Future<T> Function() submit, {
    bool Function(T)? record,
  }) {
    final scope = _ref.read(currentSubscriptionScopeProvider);
    final account = scope.$1;
    final today = DateTime.now().toIso8601String();
    final period = switch (quota) {
      BusinessQuota.marketingDispatches => today.substring(0, 10),
      BusinessQuota.reportExports => today.substring(0, 7),
      _ => throw ArgumentError.value(quota),
    };
    final key =
        'subscription_usage:${jsonEncode([account, quota.name, period])}';
    const storage = FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
      iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
      mOptions: MacOsOptions(
        useDataProtectionKeyChain: false,
        accessibility: KeychainAccessibility.first_unlock,
      ),
    );
    int? used;
    return create(
      quota,
      (_) async => used = int.tryParse(await storage.read(key: key) ?? '') ?? 0,
      () async {
        final previous = used;
        if (previous == null) return submit();
        final next = (previous + 1).toString();
        if (record == null) {
          // Reserve dispatch usage before asking Cliks to send messages.
          await storage.write(key: key, value: next);
          _ensureCurrentScope(scope);
          return submit();
        }
        final result = await submit();
        if (record(result)) await storage.write(key: key, value: next);
        return result;
      },
    );
  }

  Future<T> create<T>(
    BusinessQuota quota,
    Future<int> Function(SubscriptionLimits) count,
    Future<T> Function() submit,
  ) async {
    final scope = _ref.read(currentSubscriptionScopeProvider);
    final key = (scope.$1, quota);
    if (!_pending.add(key)) {
      throw const SubscriptionLimitException(
        'A request is already in progress. Try again after it completes.',
        showUpgrade: false,
      );
    }
    try {
      await checkQuota(quota, count: count);
      _ensureCurrentScope(scope);
      return await submit();
    } finally {
      _pending.remove(key);
    }
  }
}

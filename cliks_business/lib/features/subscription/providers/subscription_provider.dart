import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/subscription_models.dart';
import '../repositories/subscription_repository.dart';
import '../services/cashfree_payment_service.dart';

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

  Future<void> reload() async {
    final revision = ++_revision;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(_repository.getActiveSubscription);
    if (mounted && revision == _revision) state = result;
  }

  void applyActivation(ActiveSubscription subscription) {
    if (!mounted) return;
    // A verified purchase or trial response supersedes an in-flight profile read.
    _revision++;
    state = AsyncData(subscription);
  }
}

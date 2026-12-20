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
  ActiveSubscriptionNotifier(SubscriptionRepository repository)
    : super(const AsyncLoading()) {
    unawaited(_load(repository));
  }

  Future<void> _load(SubscriptionRepository repository) async {
    final result = await AsyncValue.guard(repository.getActiveSubscription);
    // A trial activation or verified purchase supersedes an in-flight profile read.
    if (mounted && state.isLoading) state = result;
  }

  void applyActivation(ActiveSubscription subscription) {
    if (mounted) state = AsyncData(subscription);
  }
}

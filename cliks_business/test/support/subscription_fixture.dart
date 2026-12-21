import 'package:clicks_business_frontend/features/subscription/models/subscription_models.dart';
import 'package:clicks_business_frontend/features/subscription/providers/subscription_provider.dart';
import 'package:clicks_business_frontend/features/subscription/repositories/subscription_repository.dart';

final standardPlan = subscriptionRepositoryProvider.overrideWith(
  (_, scope) => _FixtureSubscriptionRepository(scope, 'Standard Plan'),
);

final elitePlan = subscriptionRepositoryProvider.overrideWith(
  (_, scope) => _FixtureSubscriptionRepository(scope, 'Elite Suite'),
);

class _FixtureSubscriptionRepository extends SubscriptionRepository {
  _FixtureSubscriptionRepository(SubscriptionScope scope, this.tier)
    : super(accountEmail: scope.$1, branchId: scope.$2);

  final String tier;

  @override
  Future<ActiveSubscription?> getActiveSubscription() async =>
      ActiveSubscription(tier: tier);
}

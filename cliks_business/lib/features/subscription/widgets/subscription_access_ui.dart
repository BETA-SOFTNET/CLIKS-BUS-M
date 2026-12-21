import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/subscription_limits.dart';
import '../views/subscription_screen.dart';

Future<void> showSubscriptionLimit(
  BuildContext context,
  SubscriptionLimitException error,
) async {
  final upgrade = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(error.showUpgrade ? 'Plan limit' : 'Could not check access'),
      content: Text(error.message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Close'),
        ),
        if (error.showUpgrade)
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('View plans'),
          ),
      ],
    ),
  );
  if (upgrade == true && context.mounted) await openSubscriptionPlans(context);
}

Future<void> openSubscriptionPlans(BuildContext context) => Navigator.of(
  context,
  rootNavigator: true,
).push<void>(MaterialPageRoute(builder: (_) => const SubscriptionScreen()));

class SubscriptionFeatureGate extends ConsumerWidget {
  const SubscriptionFeatureGate({
    super.key,
    required this.minimum,
    required this.builder,
    this.quota,
  });

  final BusinessTier minimum;
  final WidgetBuilder builder;
  final BusinessQuota? quota;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentSubscriptionLimitsProvider);
    return plan.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: TextButton(
          onPressed: () {
            final scope = ref.read(currentSubscriptionScopeProvider);
            ref.read(activeSubscriptionProvider(scope).notifier).reload();
          },
          child: const Text('Could not check your plan. Retry'),
        ),
      ),
      data: (limits) {
        final allowed = quota == null
            ? limits.tier.includes(minimum)
            : quota == BusinessQuota.warehouses
            ? limits.canRegisterWarehouse(0)
            : limits.limit(quota!) > 0;
        if (allowed) return builder(context);
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline),
              const SizedBox(height: 8),
              const Text('This feature requires a plan upgrade.'),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => openSubscriptionPlans(context),
                child: const Text('View plans'),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<bool> confirmSubscriptionQuota(
  BuildContext context,
  WidgetRef ref,
  BusinessQuota quota, {
  Future<int> Function(SubscriptionLimits)? count,
}) async {
  try {
    await ref.read(subscriptionAccessProvider).checkQuota(quota, count: count);
    return context.mounted;
  } on SubscriptionLimitException catch (error) {
    if (context.mounted) await showSubscriptionLimit(context, error);
    return false;
  } catch (_) {
    if (context.mounted) {
      await showSubscriptionLimit(
        context,
        const SubscriptionLimitException(
          'Could not check current usage. Try again.',
          showUpgrade: false,
        ),
      );
    }
    return false;
  }
}

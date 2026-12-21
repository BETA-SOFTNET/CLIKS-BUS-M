import 'dart:async';

import 'package:clicks_business_frontend/features/subscription/models/subscription_limits.dart';
import 'package:clicks_business_frontend/features/subscription/models/subscription_models.dart';
import 'package:clicks_business_frontend/features/subscription/providers/subscription_provider.dart';
import 'package:clicks_business_frontend/features/subscription/repositories/subscription_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class _ProfileRepository extends SubscriptionRepository {
  _ProfileRepository(String account, this.profile)
    : super(accountEmail: account, branchId: 'All Showrooms');

  final ActiveSubscription profile;

  @override
  Future<ActiveSubscription?> getActiveSubscription() async => profile;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'monthly report usage survives recreating the provider and is account scoped',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      const starter = ActiveSubscription(tier: 'Starter Plan');
      ProviderContainer containerFor(String email) => ProviderContainer(
        overrides: [
          currentSubscriptionScopeProvider.overrideWithValue((
            email,
            'All Showrooms',
          )),
          subscriptionRepositoryProvider.overrideWith(
            (_, scope) => _ProfileRepository(scope.$1, starter),
          ),
        ],
      );
      final first = containerFor('one@example.test');
      final firstAccess = first.read(subscriptionAccessProvider);
      Future<bool> export(bool copied) async => copied;
      await firstAccess.consume(
        BusinessQuota.reportExports,
        () => export(false),
        record: (copied) => copied,
      );
      for (var i = 0; i < 3; i++) {
        await firstAccess.consume(
          BusinessQuota.reportExports,
          () => export(true),
          record: (copied) => copied,
        );
      }
      first.dispose();

      final restarted = containerFor('one@example.test');
      addTearDown(restarted.dispose);
      var exported = false;
      await expectLater(
        restarted
            .read(subscriptionAccessProvider)
            .consume(
              BusinessQuota.reportExports,
              () async => exported = true,
              record: (copied) => copied,
            ),
        throwsA(isA<SubscriptionLimitException>()),
      );
      final other = containerFor('two@example.test');
      addTearDown(other.dispose);
      expect(exported, isFalse);
      await other
          .read(subscriptionAccessProvider)
          .consume(
            BusinessQuota.reportExports,
            () async => exported = true,
            record: (copied) => copied,
          );
      expect(exported, isTrue);
    },
  );

  test('every plan gets the numeric limits in the guide', () {
    const expected = {
      'Free Plan': [0, 0, 0, 0, 0, 0, 0, 0],
      'Starter Plan': [5000, 2500, 0, 0, 0, 0, 0, 0],
      'Micro Plan': [15000, 7500, 0, 0, 0, 5, 1, 0],
      'Standard Plan': [30000, 15000, 3600, 1080, 1, 10, 3, 1],
      'Growth Plan': [50000, 25000, 7200, 1800, 3, 25, 5, 5],
      'Elite Suite': [100000, 50000, 10800, 3600, 5, 100, 10, 10],
      'Trial Plan': [100000, 50000, 10800, 3600, 5, 100, 10, 10],
    };
    for (final plan in expected.entries) {
      final limits = SubscriptionLimits(ActiveSubscription(tier: plan.key));
      expect(
        BusinessQuota.values.take(8).map(limits.limit),
        plan.value,
        reason: plan.key,
      );
    }
  });

  test('only eligible purchased add-ons increase the corresponding quotas', () {
    final profile = ActiveSubscription.fromProfile({
      'tier': 'Free Plan',
      'active_subscriptions': {
        'business': {
          'active': true,
          'plan': 'Growth Plan',
          'valid_until': '2099-01-01T00:00:00Z',
          'addons': [
            {'id': 'extra_sub_ids', 'quantity': 2},
            {'id': 'extra_branches', 'quantity': 1},
            {'id': 'sales_einvoice_packs', 'quantity': 2},
            {'id': 'eway_bill_packs', 'quantity': 1},
            {'id': 'employees', 'quantity': 3},
            {'id': 'employees', 'quantity': -5},
          ],
        },
      },
    });
    final limits = SubscriptionLimits(profile);
    expect(limits.tier, BusinessTier.growth);
    expect(limits.limit(BusinessQuota.salesInvoices), 60000);
    expect(limits.limit(BusinessQuota.warehouses), 6);
    expect(limits.limit(BusinessQuota.subIds), 5);
    expect(limits.limit(BusinessQuota.employees), 28);
    expect(limits.limit(BusinessQuota.eInvoices), 8200);
    expect(limits.limit(BusinessQuota.eWayBills), 2300);
    expect(limits.canRegisterWarehouse(5), isTrue);
    expect(limits.canRegisterWarehouse(6), isFalse);
    final micro = SubscriptionLimits(
      ActiveSubscription(
        tier: 'Micro Plan',
        addonQuantities: profile!.addonQuantities,
      ),
    );
    expect(micro.limit(BusinessQuota.subIds), 2);
    expect(micro.limit(BusinessQuota.warehouses), 0);
    expect(micro.limit(BusinessQuota.eWayBills), 0);
    expect(
      const SubscriptionLimits(
        ActiveSubscription(tier: 'Standard Plan'),
      ).canRegisterWarehouse(0),
      isFalse,
    );
  });

  test('inactive, expired and unknown plans receive Free access', () {
    for (final profile in [
      {'tier': 'Trial Plan', 'trial_expired': true},
      {'tier': 'Elite Suite', 'expires_at': '2000-01-01T00:00:00Z'},
      {'tier': 'Unknown Plan'},
      {'tier': 'Elite Suite', 'subscription_days_remaining': 0},
    ]) {
      final limits = SubscriptionLimits(
        ActiveSubscription.fromProfile(profile),
      );
      expect(limits.tier, BusinessTier.free);
    }
  });

  test('annual usage resets on the plan anniversary', () {
    final limits = SubscriptionLimits(
      ActiveSubscription(
        tier: 'Starter Plan',
        startedAt: DateTime(2024, 2, 29),
      ),
    );
    final now = DateTime(2025, 3, 1);
    expect(
      limits.annualCount([
        DateTime(2025, 2, 27),
        DateTime(2025, 2, 28),
        DateTime(2025, 3, 1),
        null,
      ], now),
      3,
    );
  });

  test(
    'creation blocks at the limit and rejects account switches in flight',
    () async {
      final scope = StateProvider<SubscriptionScope>(
        (_) => ('starter@example.test', 'Main Showroom'),
      );
      final container = ProviderContainer(
        overrides: [
          currentSubscriptionScopeProvider.overrideWith(
            (ref) => ref.watch(scope),
          ),
          subscriptionRepositoryProvider.overrideWith(
            (_, key) => _ProfileRepository(
              key.$1,
              ActiveSubscription(
                tier: key.$1.startsWith('starter')
                    ? 'Starter Plan'
                    : 'Elite Suite',
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final access = container.read(subscriptionAccessProvider);
      var posts = 0;
      Future<void> submit() async => posts++;
      await access.create(
        BusinessQuota.salesInvoices,
        (_) async => 4999,
        submit,
      );
      await expectLater(
        access.create(BusinessQuota.salesInvoices, (_) async => 5000, submit),
        throwsA(isA<SubscriptionLimitException>()),
      );
      final counting = Completer<void>();
      final count = Completer<int>();
      final request = access.create(BusinessQuota.salesInvoices, (_) {
        counting.complete();
        return count.future;
      }, submit);
      await counting.future;
      container.read(scope.notifier).state = (
        'elite@example.test',
        'Main Showroom',
      );
      count.complete(0);
      await expectLater(request, throwsA(isA<SubscriptionLimitException>()));
      expect(posts, 1);
      await access.create(
        BusinessQuota.salesInvoices,
        (_) async => 5000,
        submit,
      );
      expect(posts, 2);
    },
  );
}

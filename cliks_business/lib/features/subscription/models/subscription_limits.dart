import 'subscription_models.dart';

enum BusinessTier {
  free('Free Plan'),
  starter('Starter Plan'),
  micro('Micro Plan'),
  standard('Standard Plan'),
  growth('Growth Plan'),
  elite('Elite Suite');

  const BusinessTier(this.label);
  final String label;

  static BusinessTier fromSubscription(ActiveSubscription? subscription) {
    if (subscription == null || !subscription.isCurrent) return free;
    return switch (subscription.tier.trim().toLowerCase()) {
      'starter' || 'starter plan' => starter,
      'micro' || 'micro plan' => micro,
      'standard' || 'standard plan' => standard,
      'growth' || 'growth plan' => growth,
      'elite' ||
      'elite plan' ||
      'elite suite' ||
      'trial' ||
      'trial plan' => elite,
      _ => free,
    };
  }

  bool includes(BusinessTier minimum) => index >= minimum.index;
}

enum BusinessQuota {
  salesInvoices('sales invoices', [0, 5000, 15000, 30000, 50000, 100000]),
  purchaseBills('purchase bills', [0, 2500, 7500, 15000, 25000, 50000]),
  eInvoices('e-invoices', [0, 0, 0, 3600, 7200, 10800]),
  eWayBills('e-way bills', [0, 0, 0, 1080, 1800, 3600]),
  subIds('Sub-IDs', [0, 0, 0, 1, 3, 5]),
  employees('staff members', [0, 0, 5, 10, 25, 100]),
  bankAccounts('bank accounts', [0, 0, 1, 3, 5, 10]),
  warehouses('warehouses', [0, 0, 0, 1, 5, 10]),
  financialGroups('financial groups', [0, 2, 2, 15, 15, 15]),
  wallets('wallets', [0, 5, 5, 15, 15, 15]),
  splits('splits', [0, 15, 15, 15, 15, 15]),
  reportExports('report exports per month', [0, 3, 5, 5, 5, 5]),
  marketingDispatches('marketing dispatches per day', [0, 0, 5, 5, 5, 5]);

  const BusinessQuota(this.label, this._baseLimits);
  final String label;
  final List<int> _baseLimits;
  int baseLimit(BusinessTier tier) => _baseLimits[tier.index];
}

class SubscriptionLimits {
  const SubscriptionLimits(this.subscription);
  final ActiveSubscription? subscription;
  BusinessTier get tier => BusinessTier.fromSubscription(subscription);

  int limit(BusinessQuota quota) {
    final base = quota.baseLimit(tier);
    int addons(String id, BusinessTier minimum) =>
        tier.includes(minimum) ? subscription?.addonQuantities[id] ?? 0 : 0;
    final branches = addons('extra_branches', BusinessTier.growth);
    return base +
        switch (quota) {
          BusinessQuota.salesInvoices => branches * 10000,
          BusinessQuota.warehouses => branches,
          BusinessQuota.subIds => addons('extra_sub_ids', BusinessTier.micro),
          BusinessQuota.employees => addons('employees', BusinessTier.micro),
          BusinessQuota.eInvoices =>
            addons('sales_einvoice_packs', BusinessTier.standard) * 500,
          BusinessQuota.eWayBills =>
            addons('eway_bill_packs', BusinessTier.standard) * 500,
          _ => 0,
        };
  }

  bool isUnlimited(BusinessQuota quota) => switch (quota) {
    BusinessQuota.financialGroups ||
    BusinessQuota.reportExports ||
    BusinessQuota.wallets => tier.includes(BusinessTier.growth),
    BusinessQuota.splits => tier.includes(BusinessTier.standard),
    _ => false,
  };

  bool canRegisterWarehouse(int count) =>
      limit(BusinessQuota.warehouses) > 1 &&
      count < limit(BusinessQuota.warehouses);

  DateTime usageYearStart(DateTime now) {
    final start = subscription?.startedAt?.toLocal();
    if (start == null || start.isAfter(now)) return DateTime(now.year);
    DateTime anniversary(int year) {
      final monthEnd = DateTime(year, start.month + 1, 0).day;
      return DateTime(year, start.month, start.day.clamp(1, monthEnd));
    }

    final thisYear = anniversary(now.year);
    return now.isBefore(thisYear) ? anniversary(now.year - 1) : thisYear;
  }

  int annualCount(Iterable<DateTime?> dates, DateTime now) {
    final start = usageYearStart(now);
    return dates.where((date) => date == null || !date.isBefore(start)).length;
  }
}

class SubscriptionLimitException implements Exception {
  const SubscriptionLimitException(this.message, {this.showUpgrade = true});
  final String message;
  final bool showUpgrade;

  @override
  String toString() => message;
}

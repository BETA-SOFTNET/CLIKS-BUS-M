import '../../../core/navigation/navigation_provider.dart';
import 'subscription_limits.dart';

/// Minimum subscription tier required to open [route], or `null` if free.
BusinessTier? minimumTierForRoute(AppRoute route) {
  return switch (route) {
    AppRoute.billing ||
    AppRoute.sales ||
    AppRoute.simpleBilling ||
    AppRoute.newInvoice ||
    AppRoute.customers ||
    AppRoute.addCustomer ||
    AppRoute.purchase ||
    AppRoute.newPurchaseBill ||
    AppRoute.suppliers ||
    AppRoute.registerSupplier ||
    AppRoute.products ||
    AppRoute.stock ||
    AppRoute.registerProduct ||
    AppRoute.adjustStock ||
    AppRoute.reports ||
    AppRoute.planner ||
    AppRoute.wallet ||
    AppRoute.segregation ||
    AppRoute.splitCollect ||
    AppRoute.people => BusinessTier.starter,
    AppRoute.accounting ||
    AppRoute.expenses ||
    AppRoute.inventory ||
    AppRoute.returns ||
    AppRoute.newSalesOrder ||
    AppRoute.newCustomerReturn ||
    AppRoute.newSupplierReturn ||
    AppRoute.purchaseReturn ||
    AppRoute.newPO ||
    AppRoute.hr ||
    AppRoute.staff ||
    AppRoute.attendance ||
    AppRoute.manualPunchEntry ||
    AppRoute.regularizeMissedPunch ||
    AppRoute.payroll ||
    AppRoute.allocateEmployeeLoan ||
    AppRoute.processMonthlyPayroll ||
    AppRoute.disburseSalaryAdvance ||
    AppRoute.lodgeStaffClaim ||
    AppRoute.recordExpense ||
    AppRoute.recordAccountingEntry ||
    AppRoute.pos ||
    AppRoute.marketing ||
    AppRoute.barcodeGen => BusinessTier.micro,
    AppRoute.gst ||
    AppRoute.auditHub ||
    AppRoute.warehouse ||
    AppRoute.warehouseTransfer ||
    AppRoute.goodsInwardReceipt ||
    AppRoute.interWarehouseTransfer ||
    AppRoute.rewards ||
    AppRoute.registerWarehouse ||
    AppRoute.generateEInvoice ||
    AppRoute.generateEWayBill ||
    AppRoute.showrooms ||
    AppRoute.subIds => BusinessTier.standard,
    AppRoute.secureAuditExport ||
    AppRoute.scheduleReturnReminder => BusinessTier.elite,
    _ => null,
  };
}

/// Whether [limits] allows accessing [route].
/// Trial Plan maps to [BusinessTier.elite], granting full access.
bool canAccessRoute(SubscriptionLimits limits, AppRoute route) {
  final minimum = minimumTierForRoute(route);
  if (minimum == null) return true;
  return limits.tier.includes(minimum);
}

import '../../subscription/models/subscription_limits.dart';
import '../../subscription/models/subscription_models.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Data class representing one feature row in the 5-tier limit allocation matrix table.
class PlanComparisonFeatureItem {
  final int id;
  final String category;
  final String featureName;
  final String micro;
  final String starter;
  final String standard;
  final String growth;
  final String elite;

  const PlanComparisonFeatureItem({
    required this.id,
    required this.category,
    required this.featureName,
    required this.micro,
    required this.starter,
    required this.standard,
    required this.growth,
    required this.elite,
  });
}

/// Comprehensive 5-tier limit allocation matrix table matching Cliks Business.
class PlanFeaturesComparisonTable extends StatefulWidget {
  final bool isMobile;
  final int activeTierNumber; // 1: Starter, 2: Micro, 3: Standard, 4: Growth, 5: Elite Suite
  final ValueChanged<int>? onUpgrade;
  final bool showModuleExplorer;

  const PlanFeaturesComparisonTable({
    super.key,
    this.isMobile = false,
    this.activeTierNumber = 5,
    this.onUpgrade,
    this.showModuleExplorer = true,
  });

  static Widget buildModuleExplorerContent({
    required BuildContext context,
    required bool isMobile,
    required int activeTierNumber,
    ValueChanged<int>? onUpgrade,
  }) {
    return _PlanFeaturesComparisonTableState.buildModuleExplorerContent(
      context: context,
      isMobile: isMobile,
      activeTierNumber: activeTierNumber,
      onUpgrade: onUpgrade,
    );
  }

  @override
  State<PlanFeaturesComparisonTable> createState() =>
      _PlanFeaturesComparisonTableState();
}

class _PlanFeaturesComparisonTableState
    extends State<PlanFeaturesComparisonTable> {
  // Brand colors
  static const Color _darkForestGreen = Color(0xFF135029);

  // Horizontal scroll controller for the desktop summary table
  final ScrollController _horizontalScrollController = ScrollController();

  // Hover state tracking for rows
  int? _hoveredRowIndex;
  late int _mobileSelectedTier;

  @override
  void initState() {
    super.initState();
    _mobileSelectedTier = widget.activeTierNumber.clamp(1, 5);
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    super.dispose();
  }

  static const List<String> _categories = [
    'All Categories (93)',
    'Core Subscription & Limits 8',
    'GST API & Compliance 4',
    'Dashboard & Accounting 17',
    'Purchases & Suppliers 9',
    'Sales & Billing Center 10',
    'Products & Inventory 9',
    'POS (Point of Sale) 7',
    'HR, Staff & Payroll 5',
    'Payments & Escrow 24',
  ];

  static PlanComparisonFeatureItem _quotaRow(
    int id, String category, String title, BusinessQuota quota, {String period = ''}
  ) {
    String label(BusinessTier tier) {
      final limits = SubscriptionLimits(ActiveSubscription(tier: tier.label));
      if (limits.isUnlimited(quota)) return 'Unlimited';
      final value = quota.baseLimit(tier);
      if (value == 0) return '🔒 Locked';
      final digits = value.toString();
      final formatted = digits.length == 6
          ? '${digits[0]},${digits.substring(1, 3)},${digits.substring(3)}'
          : digits.length > 3
              ? '${digits.substring(0, digits.length - 3)},${digits.substring(digits.length - 3)}'
              : digits;
      return '$formatted$period';
    }
    return PlanComparisonFeatureItem(
      id: id,
      category: category,
      featureName: title,
      micro: label(BusinessTier.starter),
      starter: label(BusinessTier.micro),
      standard: label(BusinessTier.standard),
      growth: label(BusinessTier.growth),
      elite: label(BusinessTier.elite),
    );
  }

  static final List<PlanComparisonFeatureItem> _allFeatures = [
    // ═══════════════════════════════════════════════════════════════
    // 1. Core Subscription & Limits (8 Features)
    // ═══════════════════════════════════════════════════════════════
    _quotaRow(1, '1. Core Subscription & Limits', 'Sub-IDs', BusinessQuota.subIds),
    PlanComparisonFeatureItem(
      id: 2,
      category: '1. Core Subscription & Limits',
      featureName: 'Internal Showrooms / Godowns (Owned)',
      micro: '1 branch',
      starter: '1 branch',
      standard: '2 branch',
      growth: '5 branch',
      elite: '15 branch',
    ),
    PlanComparisonFeatureItem(
      id: 3,
      category: '1. Core Subscription & Limits',
      featureName: 'External Franchise / Partner Branches',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '🔒 Locked',
      growth: 'Upto 2 External',
      elite: 'Upto 10 External',
    ),
    _quotaRow(4, '1. Core Subscription & Limits', 'Sales invoices', BusinessQuota.salesInvoices, period: ' / year'),
    _quotaRow(5, '1. Core Subscription & Limits', 'Purchase bills', BusinessQuota.purchaseBills, period: ' / year'),
    PlanComparisonFeatureItem(
      id: 6,
      category: '1. Core Subscription & Limits',
      featureName: 'Active Stock SKUs',
      micro: '1,000',
      starter: '5,000',
      standard: '10,000',
      growth: '50,000',
      elite: '✨ Unlimited',
    ),
    PlanComparisonFeatureItem(
      id: 7,
      category: '1. Core Subscription & Limits',
      featureName: 'Cloud Storage Tracker',
      micro: '1 GB',
      starter: '5 GB',
      standard: '10 GB',
      growth: '20 GB',
      elite: '50 GB',
    ),
    PlanComparisonFeatureItem(
      id: 8,
      category: '1. Core Subscription & Limits',
      featureName: 'Auto-Backup',
      micro: '🔒 Locked',
      starter: 'Monthly',
      standard: 'Weekly',
      growth: 'Daily',
      elite: 'Daily',
    ),

    // ═══════════════════════════════════════════════════════════════
    // 2. GST API & Compliance (5 Features)
    // ═══════════════════════════════════════════════════════════════
    _quotaRow(9, '2. GST API & Compliance', 'Live e-invoices', BusinessQuota.eInvoices, period: ' / year'),
    _quotaRow(10, '2. GST API & Compliance', 'Live e-way bills', BusinessQuota.eWayBills, period: ' / year'),
    PlanComparisonFeatureItem(
      id: 12,
      category: '2. GST API & Compliance',
      featureName: 'GST Tax Summary & Day Book',
      micro: '🔒 Locked',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 13,
      category: '2. GST API & Compliance',
      featureName: 'GSTR Reports (1, 2B, 3B)',
      micro: '🔒 Locked',
      starter: 'Offline CSV/PDF',
      standard: 'GSTR-1 & 3B\nReports',
      growth: 'GSTR-1, 2B, 3B +\nIMS',
      elite: 'Full GSTR + JSON\nExport',
    ),

    // ═══════════════════════════════════════════════════════════════
    // 3. Dashboard & Accounting (17 Features)
    // ═══════════════════════════════════════════════════════════════
    PlanComparisonFeatureItem(
      id: 14,
      category: '3. Dashboard & Accounting',
      featureName: 'Business Overview Dashboard',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 15,
      category: '3. Dashboard & Accounting',
      featureName: 'Quick Action Center',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 16,
      category: '3. Dashboard & Accounting',
      featureName: 'Multi-Showroom Toggle',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: 'Yes (2 Branches)',
      growth: 'Yes (5 Branches)',
      elite: 'Yes (10 Branches)',
    ),
    PlanComparisonFeatureItem(
      id: 17,
      category: '3. Dashboard & Accounting',
      featureName: 'P&L & Balance Sheet',
      micro: '🔒 Locked',
      starter: 'P&L Only',
      standard: 'Full Statements',
      growth: 'Full Statements',
      elite: 'Full + Branch Level',
    ),
    PlanComparisonFeatureItem(
      id: 18,
      category: '3. Dashboard & Accounting',
      featureName: 'Receivables & Payables',
      micro: '🔒 Locked',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 19,
      category: '3. Dashboard & Accounting',
      featureName: 'Expense Breakdown',
      micro: '🔒 Locked',
      starter: 'Basic Groups',
      standard: 'Full Breakdown',
      growth: 'Full Breakdown',
      elite: 'Sub-accounts &\nCost Centers',
    ),
    _quotaRow(20, '3. Dashboard & Accounting', 'Bank accounts', BusinessQuota.bankAccounts),
    PlanComparisonFeatureItem(
      id: 21,
      category: '3. Dashboard & Accounting',
      featureName: 'Audit Center',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: 'Basic Auditor Role',
      growth: 'Transaction\nLocking',
      elite: 'Full Activity Audit\nLog',
    ),
    PlanComparisonFeatureItem(
      id: 22,
      category: '3. Dashboard & Accounting',
      featureName: 'Custom Chart of Accounts',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 23,
      category: '3. Dashboard & Accounting',
      featureName: 'Item-wise Expenses',
      micro: 'Basic',
      starter: 'Basic',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 24,
      category: '3. Dashboard & Accounting',
      featureName: 'Dashboard Customization',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '🔒 Locked',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 25,
      category: '3. Dashboard & Accounting',
      featureName: 'Advanced Voucher Audit & Voucher Modification History',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '🔒 Locked',
      growth: '5 limit/day',
      elite: '15 limit/day',
    ),
    PlanComparisonFeatureItem(
      id: 26,
      category: '3. Dashboard & Accounting',
      featureName: 'Sales & Revenue Reports Download (8)',
      micro: '3 Reports',
      starter: '5 Reports',
      standard: '6 Reports',
      growth: '8 Reports',
      elite: '8 Reports',
    ),
    PlanComparisonFeatureItem(
      id: 27,
      category: '3. Dashboard & Accounting',
      featureName: 'Purchase Reports Download (6)',
      micro: '2 Reports',
      starter: '3 Reports',
      standard: '4 Reports',
      growth: '6 Reports',
      elite: '6 Reports',
    ),
    PlanComparisonFeatureItem(
      id: 28,
      category: '3. Dashboard & Accounting',
      featureName: 'Stock & Inventory Reports Download (6)',
      micro: '2 Reports',
      starter: '3 Reports',
      standard: '4 Reports',
      growth: '5 Reports',
      elite: '6 Reports',
    ),
    PlanComparisonFeatureItem(
      id: 29,
      category: '3. Dashboard & Accounting',
      featureName: 'CRM & Parties Reports Download (5)',
      micro: '2 Reports',
      starter: '3 Reports',
      standard: '4 Reports',
      growth: '5 Reports',
      elite: '5 Reports',
    ),
    PlanComparisonFeatureItem(
      id: 30,
      category: '3. Dashboard & Accounting',
      featureName: 'Finance & Tax Reports Download (17)',
      micro: '3 Reports',
      starter: '5 Reports',
      standard: '8 Reports',
      growth: '13 Reports',
      elite: '17 Reports',
    ),

    // ═══════════════════════════════════════════════════════════════
    // 4. Purchases & Suppliers (9 Features) - [Screenshot 1]
    // ═══════════════════════════════════════════════════════════════
    PlanComparisonFeatureItem(
      id: 31,
      category: '4. Purchases & Suppliers',
      featureName: 'Purchases Hub Dashboard',
      micro: 'Full Dashboard',
      starter: 'Full Dashboard',
      standard: 'Full Dashboard',
      growth: 'Full Dashboard',
      elite: 'Full Dashboard',
    ),
    PlanComparisonFeatureItem(
      id: 32,
      category: '4. Purchases & Suppliers',
      featureName: 'Request Stock',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 33,
      category: '4. Purchases & Suppliers',
      featureName: 'Purchase Orders (PO)',
      micro: 'Basic POs',
      starter: 'Basic POs',
      standard: 'Full POs',
      growth: 'POs + Landed\nCost',
      elite: 'POs + Custom\nWorkflows',
    ),
    PlanComparisonFeatureItem(
      id: 34,
      category: '4. Purchases & Suppliers',
      featureName: 'Purchase Bills & Invoices',
      micro: 'Basic',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: 'Yes + Vendor Portal',
    ),
    PlanComparisonFeatureItem(
      id: 35,
      category: '4. Purchases & Suppliers',
      featureName: 'Purchase Returns',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 36,
      category: '4. Purchases & Suppliers',
      featureName: 'Supplier Directory',
      micro: 'Basic',
      starter: 'Basic',
      standard: 'Advance + Credit\nterms',
      growth: 'Advance',
      elite: 'Advance + Multi-\nCurrency',
    ),
    PlanComparisonFeatureItem(
      id: 37,
      category: '4. Purchases & Suppliers',
      featureName: 'Advance Payments Tracker',
      micro: '🔒 Locked',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 38,
      category: '4. Purchases & Suppliers',
      featureName: 'Landed Cost Allocation',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: 'Basic',
      growth: 'Advanced',
      elite: 'Multi-Currency\nLanded Cost',
    ),
    PlanComparisonFeatureItem(
      id: 39,
      category: '4. Purchases & Suppliers',
      featureName: 'Voucher Scan',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '10 scans',
      growth: '50 scans',
      elite: '200 scans',
    ),

    // ═══════════════════════════════════════════════════════════════
    // 5. Sales & Billing Center (10 Features) - [Screenshot 2]
    // ═══════════════════════════════════════════════════════════════
    PlanComparisonFeatureItem(
      id: 40,
      category: '5. Sales & Billing Center',
      featureName: 'Billing Center Dashboard',
      micro: 'Full Dashboard',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 41,
      category: '5. Sales & Billing Center',
      featureName: 'Generate Invoice',
      micro: 'Fixed Basic\nTemplates',
      starter: 'Cust. Templates',
      standard: 'Advanced\nTemplates',
      growth: 'Advanced\nTemplates',
      elite: '✨ Unlimited White-label',
    ),
    PlanComparisonFeatureItem(
      id: 42,
      category: '5. Sales & Billing Center',
      featureName: 'Sales Orders List',
      micro: '🔒 Locked',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 43,
      category: '5. Sales & Billing Center',
      featureName: 'Sales Returns',
      micro: '🔒 Locked',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 44,
      category: '5. Sales & Billing Center',
      featureName: 'Delivery Challan',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 45,
      category: '5. Sales & Billing Center',
      featureName: 'Loyalty Points Tracker',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: 'Basic Tracking',
      growth: 'Auto-Redemption',
      elite: 'Advanced Loyalty\nRules',
    ),
    PlanComparisonFeatureItem(
      id: 46,
      category: '5. Sales & Billing Center',
      featureName: 'Customer CRM Directory',
      micro: '100 Customers',
      starter: '1,000 Customers',
      standard: '5,000 Customers',
      growth: '15,000 Customers',
      elite: '25,000 Customers',
    ),
    PlanComparisonFeatureItem(
      id: 47,
      category: '5. Sales & Billing Center',
      featureName: 'Multi-Series Invoice Numbering',
      micro: '🔒 Locked',
      starter: 'Single Prefix',
      standard: '2 Prefixes',
      growth: '5 Prefixes',
      elite: '✨ Unlimited Custom Series',
    ),
    PlanComparisonFeatureItem(
      id: 48,
      category: '5. Sales & Billing Center',
      featureName: 'Remove Branding / White-Label',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '🔒 Locked',
      growth: '✓ Available',
      elite: 'Full White-Label',
    ),
    PlanComparisonFeatureItem(
      id: 49,
      category: '5. Sales & Billing Center',
      featureName: 'Marketing Campaigns',
      micro: '5 limit/day',
      starter: '10 limit/day',
      standard: '15 limit/day',
      growth: '20 limit/day',
      elite: '40 limit/day',
    ),

    // ═══════════════════════════════════════════════════════════════
    // 6. Products & Inventory (9 Features) - [Screenshot 3]
    // ═══════════════════════════════════════════════════════════════
    PlanComparisonFeatureItem(
      id: 50,
      category: '6. Products & Inventory',
      featureName: 'Stock Valuation Dashboard',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 51,
      category: '6. Products & Inventory',
      featureName: 'Low Stock SKU Alerts',
      micro: '🔒 Locked',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 52,
      category: '6. Products & Inventory',
      featureName: 'Categories & Subcategories',
      micro: 'Basic',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 53,
      category: '6. Products & Inventory',
      featureName: 'Bulk Import (CSV)',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 54,
      category: '6. Products & Inventory',
      featureName: 'Product Master Management',
      micro: 'Basic Profiles',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    _quotaRow(55, '6. Products & Inventory', 'Warehouses', BusinessQuota.warehouses),
    PlanComparisonFeatureItem(
      id: 56,
      category: '6. Products & Inventory',
      featureName: 'Price Lists',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 57,
      category: '6. Products & Inventory',
      featureName: 'Batch, Expiry & Serial Tracking',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '🔒 Locked',
      growth: 'Basic Batching',
      elite: 'Full\nBatch/Expiry/Serial',
    ),
    PlanComparisonFeatureItem(
      id: 58,
      category: '6. Products & Inventory',
      featureName: 'FMCG Distribution',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),

    // ═══════════════════════════════════════════════════════════════
    // 7. POS (Point of Sale) (7 Features) - [Screenshot 4]
    // ═══════════════════════════════════════════════════════════════
    PlanComparisonFeatureItem(
      id: 59,
      category: '7. POS (Point of Sale)',
      featureName: 'POS Checkout Interface',
      micro: 'Basic PDF Only',
      starter: '1 Counter\n(Thermal)',
      standard: '2 Counters',
      growth: '5 Counters +\nBasic Kiosk Mode',
      elite: '15 Counters +\nCustomizable Kiosk\nMode',
    ),
    PlanComparisonFeatureItem(
      id: 60,
      category: '7. POS (Point of Sale)',
      featureName: 'Batch, Expiry & Serial Tracking in POS',
      micro: '🔒 Locked',
      starter: 'Basic Support',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: 'Yes + Mobile App\nScanning',
    ),
    PlanComparisonFeatureItem(
      id: 61,
      category: '7. POS (Point of Sale)',
      featureName: 'Sold by Weight Toggle',
      micro: 'Basic',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: 'Yes + Weigh Scale\nSync',
    ),
    PlanComparisonFeatureItem(
      id: 62,
      category: '7. POS (Point of Sale)',
      featureName: 'Hold / Clear Cart',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 63,
      category: '7. POS (Point of Sale)',
      featureName: 'Payment Split',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 64,
      category: '7. POS (Point of Sale)',
      featureName: 'Thermal Receipt Printing',
      micro: '🔒 PDF Only',
      starter: '1 Format',
      standard: '2 Formats',
      growth: 'Custom Layouts',
      elite: 'Custom Layouts +\nLogo',
    ),
    PlanComparisonFeatureItem(
      id: 65,
      category: '7. POS (Point of Sale)',
      featureName: 'Simple Billing',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),

    // ═══════════════════════════════════════════════════════════════
    // 8. HR, Staff & Payroll (5 Features) - [Screenshot 5]
    // ═══════════════════════════════════════════════════════════════
    _quotaRow(66, '8. HR, Staff & Payroll', 'Staff', BusinessQuota.employees),
    PlanComparisonFeatureItem(
      id: 67,
      category: '8. HR, Staff & Payroll',
      featureName: 'Active Headcount & Payroll',
      micro: '🔒 Locked',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 68,
      category: '8. HR, Staff & Payroll',
      featureName: 'Leaves & Shifts Rosters',
      micro: '🔒 Locked',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 69,
      category: '8. HR, Staff & Payroll',
      featureName: 'Staff Reimbursements',
      micro: '🔒 Locked',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 70,
      category: '8. HR, Staff & Payroll',
      featureName: 'Automated Payroll Processing',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: 'Full Sync to\nAccounts',
    ),

    // ═══════════════════════════════════════════════════════════════
    // 9. Payments & Escrow (24 Features) - [Screenshot 5]
    // ═══════════════════════════════════════════════════════════════
    PlanComparisonFeatureItem(
      id: 71,
      category: '9. Payments & Escrow',
      featureName: 'People Network & Escrow',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 72,
      category: '9. Payments & Escrow',
      featureName: 'To Receive / To Pay Dashboard',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    _quotaRow(73, '9. Payments & Escrow', 'Financial groups', BusinessQuota.financialGroups),
    PlanComparisonFeatureItem(
      id: 74,
      category: '9. Payments & Escrow',
      featureName: 'Global Ledger',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 75,
      category: '9. Payments & Escrow',
      featureName: 'Repayment Alerts',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: 'Basic Alerts',
      growth: 'Custom Alerts',
      elite: 'Custom SMS/Email',
    ),
    PlanComparisonFeatureItem(
      id: 76,
      category: '9. Payments & Escrow',
      featureName: 'Contact Classification',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 77,
      category: '9. Payments & Escrow',
      featureName: 'Net Exposure Tracking',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 78,
      category: '9. Payments & Escrow',
      featureName: 'Payments & Cash Flow Engine',
      micro: 'Manual',
      starter: 'Basic',
      standard: 'Full',
      growth: 'Full',
      elite: 'Full',
    ),
    PlanComparisonFeatureItem(
      id: 79,
      category: '9. Payments & Escrow',
      featureName: 'Outstanding Receivables Tracker',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 80,
      category: '9. Payments & Escrow',
      featureName: 'Combined Balances View',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 81,
      category: '9. Payments & Escrow',
      featureName: 'Efficiency Rate Metric',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 82,
      category: '9. Payments & Escrow',
      featureName: 'Total Inward & Outward Flow',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 83,
      category: '9. Payments & Escrow',
      featureName: 'Log Transaction (Inward/Outward)',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 84,
      category: '9. Payments & Escrow',
      featureName: 'Segregation Goals',
      micro: 'Upto 5 Goals',
      starter: 'Upto 10 Goals',
      standard: 'Upto 20 Goals',
      growth: 'Upto 30 Goals',
      elite: '✨ Yes (Unlimited)',
    ),
    PlanComparisonFeatureItem(
      id: 85,
      category: '9. Payments & Escrow',
      featureName: 'Total Isolated Funds Tracker',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    _quotaRow(86, '9. Payments & Escrow', 'Splits', BusinessQuota.splits),
    PlanComparisonFeatureItem(
      id: 87,
      category: '9. Payments & Escrow',
      featureName: 'Group Expense Tickets',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 88,
      category: '9. Payments & Escrow',
      featureName: 'Members & Balances Tracking',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 89,
      category: '9. Payments & Escrow',
      featureName: 'Invite Member & Admin Rights',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 90,
      category: '9. Payments & Escrow',
      featureName: 'Payment Planner',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 91,
      category: '9. Payments & Escrow',
      featureName: 'Automated Reminders',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '10 limit',
      growth: '20 limit/day',
      elite: '40 limit/day',
    ),
    PlanComparisonFeatureItem(
      id: 92,
      category: '9. Payments & Escrow',
      featureName: 'Payment Reminders',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 93,
      category: '9. Payments & Escrow',
      featureName: 'Import Bank and Credit Card Statements',
      micro: '✓ Available',
      starter: '✓ Available',
      standard: '✓ Available',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
    PlanComparisonFeatureItem(
      id: 94,
      category: '9. Payments & Escrow',
      featureName: 'Late Fees',
      micro: '🔒 Locked',
      starter: '🔒 Locked',
      standard: '🔒 Locked',
      growth: '✓ Available',
      elite: '✓ Available',
    ),
  ];

  static IconData _getCategoryIcon(String category) {
    if (category.contains('Core')) return LucideIcons.layers;
    if (category.contains('GST')) return LucideIcons.fileCheck;
    if (category.contains('Dashboard')) return LucideIcons.barChart2;
    if (category.contains('Purchases')) return LucideIcons.shoppingBag;
    if (category.contains('Sales') || category.contains('Billing')) {
      return LucideIcons.receipt;
    }
    if (category.contains('Products') || category.contains('Inventory')) {
      return LucideIcons.box;
    }
    if (category.contains('POS')) return LucideIcons.store;
    if (category.contains('HR')) return LucideIcons.users;
    if (category.contains('Payments') || category.contains('Escrow')) {
      return LucideIcons.wallet;
    }
    return LucideIcons.shieldAlert;
  }

  static const List<({int tier, String name})> _tierMeta = [
    (tier: 1, name: 'Starter'),
    (tier: 2, name: 'Micro'),
    (tier: 3, name: 'Standard'),
    (tier: 4, name: 'Growth'),
    (tier: 5, name: 'Elite'),
  ];

  static String _valueForTier(PlanComparisonFeatureItem item, int tier) {
    switch (tier) {
      case 1:
        return item.micro;
      case 2:
        return item.starter;
      case 3:
        return item.standard;
      case 4:
        return item.growth;
      default:
        return item.elite;
    }
  }

  static List<PlanComparisonFeatureItem> _filterFeatures(
    String selectedCategory,
    String searchQuery,
  ) {
    return _allFeatures.where((item) {
      if (selectedCategory != 'All Categories (93)') {
        final cleanCategory = selectedCategory
            .replaceAll(RegExp(r'\s+\d+$'), '')
            .trim()
            .toLowerCase();
        final itemClean = item.category
            .replaceAll(RegExp(r'^\d+\.\s*'), '')
            .trim()
            .toLowerCase();
        if (!itemClean.contains(cleanCategory) &&
            !cleanCategory.contains(itemClean)) {
          return false;
        }
      }

      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        return item.featureName.toLowerCase().contains(q) ||
            item.category.toLowerCase().contains(q) ||
            item.micro.toLowerCase().contains(q) ||
            item.starter.toLowerCase().contains(q) ||
            item.standard.toLowerCase().contains(q) ||
            item.growth.toLowerCase().contains(q) ||
            item.elite.toLowerCase().contains(q);
      }

      return true;
    }).toList();
  }

  static void openFullMatrixModal({
    required BuildContext context,
    required bool isMobile,
    required int activeTierNumber,
    ValueChanged<int>? onUpgrade,
    String? initialCategory,
  }) {
    if (isMobile) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) {
          return DraggableScrollableSheet(
            initialChildSize: 0.92,
            minChildSize: 0.6,
            maxChildSize: 0.96,
            expand: false,
            builder: (_, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                clipBehavior: Clip.antiAlias,
                child: _FullFeatureMatrixModal(
                  isMobile: true,
                  activeTierNumber: activeTierNumber,
                  initialCategory: initialCategory ?? 'All Categories (93)',
                  scrollController: scrollController,
                  onUpgrade: onUpgrade == null
                      ? null
                      : (tier) {
                          Navigator.of(sheetContext).pop();
                          onUpgrade(tier);
                        },
                ),
              );
            },
          );
        },
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 1280,
              maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.88,
            ),
            child: _FullFeatureMatrixModal(
              isMobile: false,
              activeTierNumber: activeTierNumber,
              initialCategory: initialCategory ?? 'All Categories (93)',
              onUpgrade: onUpgrade == null
                  ? null
                  : (tier) {
                      Navigator.of(dialogContext).pop();
                      onUpgrade(tier);
                    },
            ),
          ),
        );
      },
    );
  }

  static Widget buildModuleExplorerContent({
    required BuildContext context,
    required bool isMobile,
    required int activeTierNumber,
    ValueChanged<int>? onUpgrade,
  }) {
    final moduleCats = _categories.skip(1).toList();
    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      color: const Color(0xFFFBFDFF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.layers,
                size: 15,
                color: Color(0xFF135029),
              ),
              const SizedBox(width: 6),
              Text(
                'Explore All 9 Feature Modules',
                style: GoogleFonts.inter(
                  fontSize: isMobile ? 12.5 : 13.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const Spacer(),
              Text(
                'Tap any module',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: moduleCats.map((cat) {
              final countMatch = RegExp(r'\s+(\d+)$').firstMatch(cat);
              final count = countMatch?.group(1) ?? '';
              final label = cat.replaceAll(RegExp(r'\s+\d+$'), '').trim();
              return InkWell(
                onTap: () => openFullMatrixModal(
                  context: context,
                  isMobile: isMobile,
                  activeTierNumber: activeTierNumber,
                  onUpgrade: onUpgrade,
                  initialCategory: cat,
                ),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _getCategoryIcon(label),
                        size: 13,
                        color: _darkForestGreen,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF334155),
                        ),
                      ),
                      if (count.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: Text(
                            count,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _darkForestGreen,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: isMobile ? double.infinity : null,
            child: ElevatedButton.icon(
              onPressed: () => openFullMatrixModal(
                context: context,
                isMobile: isMobile,
                activeTierNumber: activeTierNumber,
                onUpgrade: onUpgrade,
              ),
              icon: const Icon(LucideIcons.maximize2, size: 15),
              label: Text(
                'Compare All 93 Features',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _darkForestGreen,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openFullMatrixModal({String? initialCategory}) {
    openFullMatrixModal(
      context: context,
      isMobile: widget.isMobile,
      activeTierNumber: widget.activeTierNumber,
      onUpgrade: widget.onUpgrade,
      initialCategory: initialCategory,
    );
  }

  @override
  Widget build(BuildContext context) {
    final highlightFeatures = _allFeatures.take(7).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── 1. COMPACT SUMMARY HEADER ───
          _buildCardHeader(),

          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // ─── 2. KEY QUOTAS SNAPSHOT (7 CORE LIMITS) ───
          _buildCompactKeyQuotas(highlightFeatures),

          if (widget.showModuleExplorer) ...[
            const Divider(height: 1, color: Color(0xFFE2E8F0)),

            // ─── 3. EXPLORE BY MODULE + COMPARE ALL CTA ───
            _buildModuleExplorerFooter(),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactKeyQuotas(List<PlanComparisonFeatureItem> highlights) {
    if (widget.isMobile) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Key Quotas at a Glance',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF334155),
                  ),
                ),
                const Spacer(),
                Text(
                  'Tap tier to preview',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(3.5),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: _tierMeta.map((t) {
                  final selected = _mobileSelectedTier == t.tier;
                  final isCurrent = widget.activeTierNumber == t.tier;
                  return Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _mobileSelectedTier = t.tier),
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? _darkForestGreen : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                t.name,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFF475569),
                                ),
                              ),
                              if (isCurrent) ...[
                                const SizedBox(width: 3.5),
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFF4ADE80)
                                        : const Color(0xFF16A34A),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: highlights.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final item = entry.value;
                  final val = _valueForTier(item, _mobileSelectedTier);
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: idx.isEven ? Colors.white : const Color(0xFFFAFCFF),
                      border: idx == 0
                          ? null
                          : const Border(
                              top: BorderSide(color: Color(0xFFF1F5F9)),
                            ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            item.featureName,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          flex: 2,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _buildTierValueCell(
                              rawText: val,
                              tierNumber: _mobileSelectedTier,
                              isCurrent: widget.activeTierNumber == _mobileSelectedTier,
                              isLast: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            if (widget.onUpgrade != null &&
                _mobileSelectedTier != widget.activeTierNumber) ...[
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () => widget.onUpgrade!(_mobileSelectedTier),
                style: FilledButton.styleFrom(
                  backgroundColor: _darkForestGreen,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'Switch to ${_tierMeta[_mobileSelectedTier - 1].name}',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      );
    }

    const double featureColWidth = 280.0;
    const double totalTableWidth = 1140.0;

    return Scrollbar(
      controller: _horizontalScrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _horizontalScrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: SizedBox(
          width: totalTableWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTableHeader(featureColWidth),
              ...highlights.asMap().entries.map((entry) {
                return _buildFeatureComparisonRow(
                  item: entry.value,
                  rowIndex: entry.key,
                  featureColWidth: featureColWidth,
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModuleExplorerFooter() {
    return buildModuleExplorerContent(
      context: context,
      isMobile: widget.isMobile,
      activeTierNumber: widget.activeTierNumber,
      onUpgrade: widget.onUpgrade,
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 1. TOP CARD HEADER (Icon + Matrix Title + Subtitle)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildCardHeader() {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: widget.isMobile ? 16 : 24,
        vertical: 16,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F4EA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCEEAD6)),
            ),
            child: const Center(
              child: Icon(
                LucideIcons.shieldCheck,
                color: Color(0xFF135029),
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Plan Features & Limits',
                  style: GoogleFonts.inter(
                    fontSize: widget.isMobile ? 15.5 : 19,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Key quotas at a glance · 93 features across 9 modules',
                  style: GoogleFonts.inter(
                    fontSize: widget.isMobile ? 11.5 : 13,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          if (!widget.isMobile) ...[
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: () => _openFullMatrixModal(),
              icon: const Icon(LucideIcons.table2, size: 15),
              label: Text(
                'Full Matrix',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _darkForestGreen,
                side: const BorderSide(color: Color(0xFFBBF7D0)),
                backgroundColor: const Color(0xFFF0FDF4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTableHeader(double featureColWidth) {
    return _PlanMatrixHelpers.buildTableHeader(
      featureColWidth: featureColWidth,
      activeTierNumber: widget.activeTierNumber,
      onUpgrade: widget.onUpgrade,
    );
  }

  Widget _buildFeatureComparisonRow({
    required PlanComparisonFeatureItem item,
    required int rowIndex,
    required double featureColWidth,
  }) {
    return _PlanMatrixHelpers.buildFeatureComparisonRow(
      item: item,
      rowIndex: rowIndex,
      featureColWidth: featureColWidth,
      activeTierNumber: widget.activeTierNumber,
      isHovered: _hoveredRowIndex == rowIndex,
      onHoverChanged: (hovering) {
        setState(() => _hoveredRowIndex = hovering ? rowIndex : null);
      },
    );
  }

  Widget _buildTierValueCell({
    required String rawText,
    required int tierNumber,
    required bool isCurrent,
    bool isLast = false,
  }) {
    return _PlanMatrixHelpers.buildTierValueCell(
      rawText: rawText,
      tierNumber: tierNumber,
      isCurrent: isCurrent,
      isLast: isLast,
    );
  }
}

class _PlanMatrixHelpers {
  static const Color _darkForestGreen = Color(0xFF135029);
  // ═══════════════════════════════════════════════════════════════
  // TABLE HEADER ROW (Platform/Feature + 5 Tiers)
  // ═══════════════════════════════════════════════════════════════
  static Widget buildTableHeader({
    required double featureColWidth,
    required int activeTierNumber,
    ValueChanged<int>? onUpgrade,
  }) {
    return Container(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. PLATFORM / FEATURE HEADER ──
          Container(
            width: featureColWidth,
            height: 140,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(
                bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.5),
                right: BorderSide(color: Color(0xFFE2E8F0), width: 1),
                left: BorderSide(color: Color(0xFFE2E8F0), width: 1),
                top: BorderSide(color: Color(0xFFE2E8F0), width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Platform Features',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Compare exact quotas & parameters',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),

          // ── 2. STARTER (Teal #0F766E) ──
          Expanded(
            child: _buildTierHeaderColumn(
              activeTierNumber: activeTierNumber,
              onUpgrade: onUpgrade,
              tierNumber: 1,
              title: 'Starter',
              annualPrice: '₹3,000 / yr',
              monthlySubtext: '₹250 / mo',
              buttonText: 'Select Starter',
              backgroundColor: const Color(0xFF0F766E),
              isCurrent: activeTierNumber == 1,
            ),
          ),

          // ── 3. MICRO (Green #16A34A) ──
          Expanded(
            child: _buildTierHeaderColumn(
              activeTierNumber: activeTierNumber,
              onUpgrade: onUpgrade,
              tierNumber: 2,
              title: 'Micro',
              annualPrice: '₹6,996 / yr',
              monthlySubtext: '₹583 / mo',
              buttonText: 'Select Micro',
              backgroundColor: const Color(0xFF16A34A),
              isCurrent: activeTierNumber == 2,
            ),
          ),

          // ── 4. STANDARD (Royal Blue #2563EB with RECOMMENDED badge) ──
          Expanded(
            child: _buildTierHeaderColumn(
              activeTierNumber: activeTierNumber,
              onUpgrade: onUpgrade,
              tierNumber: 3,
              title: 'Standard',
              annualPrice: '₹10,788 / yr',
              monthlySubtext: '₹899 / mo',
              buttonText: 'Select Standard',
              topBadgeText: 'RECOMMENDED',
              backgroundColor: const Color(0xFF2563EB),
              isCurrent: activeTierNumber == 3,
            ),
          ),

          // ── 5. GROWTH (Sky Blue #0284C7) ──
          Expanded(
            child: _buildTierHeaderColumn(
              activeTierNumber: activeTierNumber,
              onUpgrade: onUpgrade,
              tierNumber: 4,
              title: 'Growth',
              annualPrice: '₹17,988 / yr',
              monthlySubtext: '₹1,499 / mo',
              buttonText: 'Select Growth',
              backgroundColor: const Color(0xFF0284C7),
              isCurrent: activeTierNumber == 4,
            ),
          ),

          // ── 6. ELITE (Purple #7C3AED) ──
          Expanded(
            child: _buildTierHeaderColumn(
              activeTierNumber: activeTierNumber,
              onUpgrade: onUpgrade,
              tierNumber: 5,
              title: 'Elite',
              annualPrice: '₹29,988 / yr',
              monthlySubtext: '₹2,499 / mo',
              buttonText: 'CURRENT PLAN',
              backgroundColor: const Color(0xFF7C3AED),
              isCurrent: activeTierNumber == 5,
              isLast: true,
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // SINGLE TIER HEADER COLUMN
  // ═══════════════════════════════════════════════════════════════
  static Widget _buildTierHeaderColumn({
    required int activeTierNumber,
    ValueChanged<int>? onUpgrade,
    required int tierNumber,
    required String title,
    required String annualPrice,
    required String monthlySubtext,
    required String buttonText,
    String? topBadgeText,
    required Color backgroundColor,
    required bool isCurrent,
    bool isLast = false,
  }) {
    return Container(
      height: 140,
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(
          top: BorderSide(color: backgroundColor, width: 1),
          bottom: const BorderSide(color: Color(0xFFE2E8F0), width: 1.5),
          right: isLast
              ? BorderSide(color: backgroundColor, width: 1)
              : BorderSide(color: Colors.white.withValues(alpha: 0.15), width: 1),
        ),
      ),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          if (topBadgeText != null)
            Positioned(
              top: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                decoration: const BoxDecoration(
                  color: Color(0xFFF59E0B),
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
                ),
                child: Text(
                  topBadgeText,
                  style: GoogleFonts.inter(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.only(
              left: 10,
              right: 10,
              top: topBadgeText != null ? 18 : 12,
              bottom: 10,
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      annualPrice,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      monthlySubtext,
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () {
                        if (!isCurrent && onUpgrade != null) {
                          onUpgrade(tierNumber);
                        }
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5.5,
                        ),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? Colors.white.withValues(alpha: 0.25)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: isCurrent
                              ? null
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.12),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                        ),
                        child: Text(
                          buttonText,
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: isCurrent ? Colors.white : backgroundColor,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // SINGLE FEATURE COMPARISON ROW
  // ═══════════════════════════════════════════════════════════════
  static Widget buildFeatureComparisonRow({
    required PlanComparisonFeatureItem item,
    required int rowIndex,
    required double featureColWidth,
    required int activeTierNumber,
    required bool isHovered,
    required ValueChanged<bool> onHoverChanged,
  }) {
    final isEven = rowIndex % 2 == 0;
    final baseColor = isHovered
        ? const Color(0xFFF8FAFC)
        : (isEven ? Colors.white : const Color(0xFFFAFCFF));

    return MouseRegion(
      onEnter: (_) => onHoverChanged(true),
      onExit: (_) => onHoverChanged(false),
      child: Container(
        decoration: BoxDecoration(
          color: baseColor,
          border: const Border(
            bottom: BorderSide(color: Color(0xFFF1F5F9), width: 1.0),
            left: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
            right: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── 1. FEATURE NAME COLUMN ──
              Container(
                width: featureColWidth,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.featureName,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E293B),
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── 2. TIER 1 (MICRO) VALUE CELL ──
              Expanded(
                child: buildTierValueCell(
                  rawText: item.micro,
                  tierNumber: 1,
                  isCurrent: activeTierNumber == 1,
                ),
              ),

              // ── 3. TIER 2 (STARTER) VALUE CELL ──
              Expanded(
                child: buildTierValueCell(
                  rawText: item.starter,
                  tierNumber: 2,
                  isCurrent: activeTierNumber == 2,
                ),
              ),

              // ── 4. TIER 3 (STANDARD) VALUE CELL ──
              Expanded(
                child: buildTierValueCell(
                  rawText: item.standard,
                  tierNumber: 3,
                  isCurrent: activeTierNumber == 3,
                ),
              ),

              // ── 5. TIER 4 (GROWTH) VALUE CELL ──
              Expanded(
                child: buildTierValueCell(
                  rawText: item.growth,
                  tierNumber: 4,
                  isCurrent: activeTierNumber == 4,
                ),
              ),

              // ── 6. TIER 5 (ELITE) VALUE CELL ──
              Expanded(
                child: buildTierValueCell(
                  rawText: item.elite,
                  tierNumber: 5,
                  isCurrent: activeTierNumber == 5,
                  isLast: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // CELL VALUE RENDERER
  // ═══════════════════════════════════════════════════════════════
  static Widget buildTierValueCell({
    required String rawText,
    required int tierNumber,
    required bool isCurrent,
    bool isLast = false,
  }) {
    final textTrim = rawText.trim();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: isCurrent ? const Color(0xFFF0FDF4).withValues(alpha: 0.3) : null,
        border: Border(
          right: isLast
              ? BorderSide.none
              : const BorderSide(color: Color(0xFFF1F5F9), width: 1.0),
        ),
      ),
      child: Center(
        child: _formatCellValue(textTrim),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // CELL VALUE FORMATTER (Locked Badges, Available Badges, Text)
  // ═══════════════════════════════════════════════════════════════
  static Widget _formatCellValue(String text) {
    // 1. Red locked badge: "🔒 Locked"
    if (text == '🔒 Locked') {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFECACA), width: 0.8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.lock, size: 11, color: Color(0xFFEF4444)),
              const SizedBox(width: 4),
              Text(
                'Locked',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 2. Red locked with quota: starts with "🔒" (e.g. "🔒 (0/day)")
    if (text.startsWith('🔒')) {
      final quota = text.replaceFirst('🔒', '').trim();
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFECACA), width: 0.8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.lock, size: 11, color: Color(0xFFEF4444)),
              const SizedBox(width: 4),
              Text(
                quota.isNotEmpty ? quota : 'Locked',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 3. Green Available badge: "✓ Available"
    if (text == '✓ Available') {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFDCFCE7),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFBBF7D0), width: 0.8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.check, size: 11, color: Color(0xFF16A34A)),
              const SizedBox(width: 4),
              Text(
                'Available',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF166534),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 4. Emerald Unlimited badge: "✨ Unlimited" / "✨ Unlimited White-label" / "✨ Unlimited Custom Series"
    if (text.contains('Unlimited')) {
      final label = text.replaceAll('✨', '').trim();
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF059669),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.sparkles, size: 11, color: Colors.white),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 5. Standard text representation
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF334155),
          height: 1.25,
        ),
      ),
    );
  }

  static Widget buildTableFooterActions({
    required double featureColWidth,
    required int activeTierNumber,
    ValueChanged<int>? onUpgrade,
  }) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
        border: Border(
          bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.5),
          left: BorderSide(color: Color(0xFFE2E8F0), width: 1),
          right: BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: featureColWidth,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Text(
              'Upgrade or change workspace plan:',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF475569),
              ),
            ),
          ),
          Expanded(child: _buildFooterActionButton(1, 'Select Starter', const Color(0xFF0F766E), activeTierNumber, onUpgrade)),
          Expanded(child: _buildFooterActionButton(2, 'Select Micro', const Color(0xFF16A34A), activeTierNumber, onUpgrade)),
          Expanded(child: _buildFooterActionButton(3, 'Select Standard', const Color(0xFF2563EB), activeTierNumber, onUpgrade)),
          Expanded(child: _buildFooterActionButton(4, 'Select Growth', const Color(0xFF0284C7), activeTierNumber, onUpgrade)),
          Expanded(child: _buildFooterActionButton(5, 'Select Elite', const Color(0xFF7C3AED), activeTierNumber, onUpgrade)),
        ],
      ),
    );
  }

  static Widget _buildFooterActionButton(
    int tierNumber,
    String label,
    Color color,
    int activeTierNumber,
    ValueChanged<int>? onUpgrade,
  ) {
    final isCurrent = activeTierNumber == tierNumber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: ElevatedButton(
        onPressed: isCurrent || onUpgrade == null
            ? null
            : () => onUpgrade(tierNumber),
        style: ElevatedButton.styleFrom(
          backgroundColor: isCurrent ? const Color(0xFFE2E8F0) : color,
          foregroundColor: isCurrent ? const Color(0xFF94A3B8) : Colors.white,
          elevation: isCurrent ? 0 : 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        ),
        child: Text(
          isCurrent ? 'Active Plan' : label,
          style: GoogleFonts.inter(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

}

class _FullFeatureMatrixModal extends StatefulWidget {
  final bool isMobile;
  final int activeTierNumber;
  final String initialCategory;
  final ScrollController? scrollController;
  final ValueChanged<int>? onUpgrade;

  const _FullFeatureMatrixModal({
    required this.isMobile,
    required this.activeTierNumber,
    required this.initialCategory,
    this.scrollController,
    this.onUpgrade,
  });

  @override
  State<_FullFeatureMatrixModal> createState() => _FullFeatureMatrixModalState();
}

class _FullFeatureMatrixModalState extends State<_FullFeatureMatrixModal> {
  static const Color _darkForestGreen = Color(0xFF135029);

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _horizontalScrollController = ScrollController();

  String _searchQuery = '';
  late String _selectedCategory;
  final Set<String> _collapsedCategories = {};
  int? _hoveredRowIndex;
  late int _mobileSelectedTier;
  bool _compareTwoPlans = false;
  late int _compareSecondTier;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _mobileSelectedTier = widget.activeTierNumber.clamp(1, 5);
    _compareSecondTier = _mobileSelectedTier == 5 ? 3 : 5;

    // When opening "All Categories", keep only the first category expanded by default
    // so the modal stays scannable and professional instead of an overwhelming wall.
    if (_selectedCategory == 'All Categories (93)') {
      final allCats = _PlanFeaturesComparisonTableState._allFeatures
          .map((f) => f.category)
          .toList();
      if (allCats.isNotEmpty) {
        final firstCat = allCats.first;
        _collapsedCategories.addAll(allCats.where((c) => c != firstCat));
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _horizontalScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final features = _PlanFeaturesComparisonTableState._filterFeatures(
      _selectedCategory,
      _searchQuery,
    );

    return Column(
      children: [
        if (widget.isMobile)
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

        // ─── MODAL HEADER ───
        Padding(
          padding: EdgeInsets.fromLTRB(
            widget.isMobile ? 16 : 24,
            widget.isMobile ? 8 : 18,
            widget.isMobile ? 12 : 18,
            12,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F4EA),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFCEEAD6)),
                ),
                child: const Icon(
                  LucideIcons.shieldCheck,
                  color: _darkForestGreen,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Full Feature & Limit Matrix',
                      style: GoogleFonts.inter(
                        fontSize: widget.isMobile ? 16 : 19,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      '${features.length} features shown across 5 plans',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, size: 20),
                color: const Color(0xFF475569),
                tooltip: 'Close',
              ),
            ],
          ),
        ),

        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        // ─── SEARCH & CATEGORY FILTER BAR ───
        _buildModalFilterBar(),

        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        // ─── SCROLLABLE MATRIX CONTENT ───
        Expanded(
          child: features.isEmpty
              ? _buildEmptyState()
              : widget.isMobile
                  ? _buildMobileMatrix(features)
                  : _buildDesktopMatrix(features),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.search, size: 36, color: Color(0xFF94A3B8)),
            const SizedBox(height: 12),
            Text(
              'No features match "$_searchQuery"',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF334155),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Try adjusting your search terms or selecting a different module.',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: const Color(0xFF64748B),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModalFilterBar() {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.isMobile ? 14 : 24,
        vertical: 12,
      ),
      color: const Color(0xFFFBFDFF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) => setState(() => _searchQuery = val),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: const Color(0xFF1E293B),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search features (e.g. e-invoice, payroll, escrow)...',
                      hintStyle: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: const Color(0xFF94A3B8),
                      ),
                      prefixIcon: const Icon(
                        LucideIcons.search,
                        size: 16,
                        color: Color(0xFF94A3B8),
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(LucideIcons.x, size: 14),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _buildExpandCollapseButton(
                label: 'Expand',
                icon: LucideIcons.chevronDown,
                onTap: () => setState(() => _collapsedCategories.clear()),
              ),
              const SizedBox(width: 6),
              _buildExpandCollapseButton(
                label: 'Collapse',
                icon: LucideIcons.chevronUp,
                onTap: () => setState(() {
                  _collapsedCategories.addAll(
                    _PlanFeaturesComparisonTableState._allFeatures
                        .map((f) => f.category)
                        .toSet(),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: _PlanFeaturesComparisonTableState._categories.map((cat) {
                final isSelected = _selectedCategory == cat;
                final label = cat == 'All Categories (93)'
                    ? 'All (93)'
                    : cat.replaceAll(RegExp(r'\s+\d+$'), '').trim();
                return Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _selectedCategory = cat;
                        if (cat != 'All Categories (93)') {
                          _collapsedCategories.clear();
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? _darkForestGreen : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? _darkForestGreen
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Text(
                        label,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandCollapseButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: const Color(0xFF475569)),
            if (!widget.isMobile) ...[
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF475569),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMobileMatrix(List<PlanComparisonFeatureItem> features) {
    final grouped = <String, List<PlanComparisonFeatureItem>>{};
    for (final f in features) {
      grouped.putIfAbsent(f.category, () => []).add(f);
    }

    final forceExpanded =
        _searchQuery.isNotEmpty || _selectedCategory != 'All Categories (93)';

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(14),
      children: [
        // Tier selector + Compare 2 Plans toggle
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: _PlanFeaturesComparisonTableState._tierMeta.map((t) {
                    final selected = _mobileSelectedTier == t.tier;
                    final isCurrent = widget.activeTierNumber == t.tier;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () => setState(() => _mobileSelectedTier = t.tier),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? _darkForestGreen : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected
                                  ? _darkForestGreen
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                t.name,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFF334155),
                                ),
                              ),
                              if (isCurrent) ...[
                                const SizedBox(width: 5),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFF4ADE80)
                                        : const Color(0xFF16A34A),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            InkWell(
              onTap: () => setState(() => _compareTwoPlans = !_compareTwoPlans),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _compareTwoPlans
                      ? const Color(0xFFF0FDF4)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _compareTwoPlans
                        ? const Color(0xFF86EFAC)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.gitCompareArrows,
                      size: 14,
                      color: _compareTwoPlans
                          ? _darkForestGreen
                          : const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Compare 2 Plans',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _compareTwoPlans
                            ? _darkForestGreen
                            : const Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_compareTwoPlans) ...[
              const SizedBox(width: 8),
              Text(
                'vs',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButtonHideUnderline(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButton<int>(
                    value: _compareSecondTier,
                    isDense: true,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                    items: _PlanFeaturesComparisonTableState._tierMeta
                        .map(
                          (t) => DropdownMenuItem(
                            value: t.tier,
                            child: Text(t.name),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _compareSecondTier = val);
                    },
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (widget.onUpgrade != null &&
                _mobileSelectedTier != widget.activeTierNumber)
              TextButton(
                onPressed: () => widget.onUpgrade!(_mobileSelectedTier),
                child: Text(
                  'Select ${_PlanFeaturesComparisonTableState._tierMeta[_mobileSelectedTier - 1].name}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _darkForestGreen,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        ...grouped.entries.map((entry) {
          final category = entry.key;
          final items = entry.value;
          final isCollapsed =
              !forceExpanded && _collapsedCategories.contains(category);

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: () {
                    setState(() {
                      if (isCollapsed) {
                        _collapsedCategories.remove(category);
                      } else {
                        _collapsedCategories.add(category);
                      }
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    color: const Color(0xFFF0FDF4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            category,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: _darkForestGreen,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFBBF7D0),
                            ),
                          ),
                          child: Text(
                            '${items.length}',
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: _darkForestGreen,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          isCollapsed
                              ? LucideIcons.chevronDown
                              : LucideIcons.chevronUp,
                          size: 14,
                          color: _darkForestGreen,
                        ),
                      ],
                    ),
                  ),
                ),
                if (!isCollapsed)
                  ...items.asMap().entries.map((rowEntry) {
                    final idx = rowEntry.key;
                    final item = rowEntry.value;
                    final val1 = _PlanFeaturesComparisonTableState._valueForTier(
                      item,
                      _mobileSelectedTier,
                    );
                    final val2 = _PlanFeaturesComparisonTableState._valueForTier(
                      item,
                      _compareSecondTier,
                    );
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: idx.isEven
                            ? Colors.white
                            : const Color(0xFFFAFCFF),
                        border: const Border(
                          top: BorderSide(color: Color(0xFFF1F5F9)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: _compareTwoPlans ? 4 : 3,
                            child: Text(
                              item.featureName,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: _PlanMatrixHelpers.buildTierValueCell(
                                rawText: val1,
                                tierNumber: _mobileSelectedTier,
                                isCurrent:
                                    widget.activeTierNumber == _mobileSelectedTier,
                                isLast: !_compareTwoPlans,
                              ),
                            ),
                          ),
                          if (_compareTwoPlans) ...[
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 2,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: _PlanMatrixHelpers.buildTierValueCell(
                                  rawText: val2,
                                  tierNumber: _compareSecondTier,
                                  isCurrent:
                                      widget.activeTierNumber == _compareSecondTier,
                                  isLast: true,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDesktopMatrix(List<PlanComparisonFeatureItem> features) {
    const double featureColWidth = 280.0;
    const double totalTableWidth = 1200.0;

    final grouped = <String, List<PlanComparisonFeatureItem>>{};
    for (final item in features) {
      grouped.putIfAbsent(item.category, () => []).add(item);
    }

    final forceExpanded =
        _searchQuery.isNotEmpty || _selectedCategory != 'All Categories (93)';

    int rowIndex = 0;
    final List<Widget> rows = [];
    grouped.forEach((category, items) {
      final isCollapsed =
          !forceExpanded && _collapsedCategories.contains(category);
      rows.add(_buildDesktopCategoryHeader(category, items.length, isCollapsed));
      if (!isCollapsed) {
        for (final item in items) {
          final currentIdx = rowIndex++;
          rows.add(
            _PlanMatrixHelpers.buildFeatureComparisonRow(
              item: item,
              rowIndex: currentIdx,
              featureColWidth: featureColWidth,
              activeTierNumber: widget.activeTierNumber,
              isHovered: _hoveredRowIndex == currentIdx,
              onHoverChanged: (hovering) {
                setState(() => _hoveredRowIndex = hovering ? currentIdx : null);
              },
            ),
          );
        }
      }
    });

    return Scrollbar(
      controller: _horizontalScrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          controller: _horizontalScrollController,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: SizedBox(
            width: totalTableWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PlanMatrixHelpers.buildTableHeader(
                  featureColWidth: featureColWidth,
                  activeTierNumber: widget.activeTierNumber,
                  onUpgrade: widget.onUpgrade,
                ),
                ...rows,
                _PlanMatrixHelpers.buildTableFooterActions(
                  featureColWidth: featureColWidth,
                  activeTierNumber: widget.activeTierNumber,
                  onUpgrade: widget.onUpgrade,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopCategoryHeader(
    String category,
    int count,
    bool isCollapsed,
  ) {
    return InkWell(
      onTap: () {
        setState(() {
          if (isCollapsed) {
            _collapsedCategories.remove(category);
          } else {
            _collapsedCategories.add(category);
          }
        });
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: const BoxDecoration(
          color: Color(0xFFF0FDF4),
          border: Border(
            top: BorderSide(color: Color(0xFFDCFCE7), width: 1.0),
            bottom: BorderSide(color: Color(0xFFDCFCE7), width: 1.0),
            left: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
            right: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: const Color(0xFF166534),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Center(
                child: Icon(
                  _PlanFeaturesComparisonTableState._getCategoryIcon(category),
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                category,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _darkForestGreen,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Text(
                '$count features',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _darkForestGreen,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isCollapsed ? LucideIcons.chevronDown : LucideIcons.chevronUp,
              size: 16,
              color: _darkForestGreen,
            ),
          ],
        ),
      ),
    );
  }
}

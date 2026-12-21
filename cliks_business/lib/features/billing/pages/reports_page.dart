import '../../subscription/models/subscription_limits.dart';
import '../../subscription/providers/subscription_provider.dart';
import '../../subscription/widgets/subscription_access_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../data/account_provider.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../reports/models/reports_models.dart';
import '../reports/providers/reports_state_provider.dart';
import '../reports/services/reports_api_service.dart';
import '../widgets/report_viewer_dialog.dart';

class _TabItem {
  final String label;
  final IconData icon;
  const _TabItem(this.label, this.icon);
}

class _ReportCardData {
  final String title;
  final String subtitle;
  final String category;
  final IconData icon;

  const _ReportCardData({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
  });
}

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  static const Color _magenta = Color(0xFFD61F69);
  static const Color _magentaSoft = Color(0xFFFDF2F8);

  int _activeTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(reportsStateProvider.notifier).loadDashboardSummary();
      }
    });
  }

  final List<_TabItem> _tabs = const [
    _TabItem('All Reports', LucideIcons.barChart2),
    _TabItem('Sales & Revenue', LucideIcons.trendingUp),
    _TabItem('Purchases', LucideIcons.shoppingBag),
    _TabItem('Stock & Inventory', LucideIcons.box),
    _TabItem('CRM & Parties', LucideIcons.users),
    _TabItem('Finance & Tax', LucideIcons.fileText),
  ];

  final List<_ReportCardData> _salesReports = const [
    _ReportCardData(
      title: 'Sales Summary',
      subtitle: 'Daily, monthly and yearly sales performance.',
      category: 'Sales & Revenue',
      icon: LucideIcons.trendingUp,
    ),
    _ReportCardData(
      title: 'Item-wise Sales',
      subtitle: 'Breakdown of sales by individual products.',
      category: 'Sales & Revenue',
      icon: LucideIcons.box,
    ),
    _ReportCardData(
      title: 'Party-wise Sales',
      subtitle: 'Total sales attributed to each customer.',
      category: 'Sales & Revenue',
      icon: LucideIcons.users,
    ),
    _ReportCardData(
      title: 'Bill-wise Profit',
      subtitle: 'Margin calculation and profitability breakdown per invoice.',
      category: 'Sales & Revenue',
      icon: LucideIcons.arrowUpRight,
    ),
    _ReportCardData(
      title: 'Discount Report',
      subtitle: 'Overall audit of bill-level discounts disbursed.',
      category: 'Sales & Revenue',
      icon: LucideIcons.indianRupee,
    ),
    _ReportCardData(
      title: 'Item-wise Discount',
      subtitle: 'Audit of discounts assigned per inventory line item.',
      category: 'Sales & Revenue',
      icon: LucideIcons.pieChart,
    ),
    _ReportCardData(
      title: 'Sales Returns Analysis',
      subtitle: 'Credit notes issued and return rate tracking.',
      category: 'Sales & Revenue',
      icon: LucideIcons.arrowDownRight,
    ),
    _ReportCardData(
      title: 'Sales Forecasting',
      subtitle: 'Multi-year predictive sales projection across calendar years.',
      category: 'Sales & Revenue',
      icon: LucideIcons.lineChart,
    ),
  ];

  final List<_ReportCardData> _purchasesReports = const [
    _ReportCardData(
      title: 'Purchases Register',
      subtitle: 'Complete log of inward bills and purchase invoices.',
      category: 'Purchases',
      icon: LucideIcons.shoppingBag,
    ),
    _ReportCardData(
      title: 'Vendor-wise Procurement',
      subtitle: 'Supplier procurement volume and spend distribution.',
      category: 'Purchases',
      icon: LucideIcons.store,
    ),
    _ReportCardData(
      title: 'Sales/Purchase Orders',
      subtitle: 'Order fulfillment status and pending deliveries.',
      category: 'Purchases',
      icon: LucideIcons.fileText,
    ),
    _ReportCardData(
      title: 'Sales/Purchases by Category',
      subtitle: 'Category-wise turnover vs procurement cost.',
      category: 'Purchases',
      icon: LucideIcons.pieChart,
    ),
    _ReportCardData(
      title: 'Procurement Payout Registry',
      subtitle: 'Vendor payments settled across cash and bank.',
      category: 'Purchases',
      icon: LucideIcons.creditCard,
    ),
    _ReportCardData(
      title: 'Pending Vendor Dues',
      subtitle: 'Outstanding payables and overdue supplier bills.',
      category: 'Purchases',
      icon: LucideIcons.calendar,
    ),
  ];

  final List<_ReportCardData> _stockReports = const [
    _ReportCardData(
      title: 'Stock Summary',
      subtitle: 'Live closing stock quantities and valuation.',
      category: 'Stock & Inventory',
      icon: LucideIcons.box,
    ),
    _ReportCardData(
      title: 'Low Stock Report',
      subtitle: 'Items below minimum stock and reorder thresholds.',
      category: 'Stock & Inventory',
      icon: LucideIcons.arrowDownRight,
    ),
    _ReportCardData(
      title: 'Stock by Item Category',
      subtitle: 'Inventory valuation grouped by product category.',
      category: 'Stock & Inventory',
      icon: LucideIcons.pieChart,
    ),
    _ReportCardData(
      title: 'Stock Movement',
      subtitle: 'Inward, outward, and adjustment audit trail.',
      category: 'Stock & Inventory',
      icon: LucideIcons.history,
    ),
    _ReportCardData(
      title: 'Warehouse Capacity',
      subtitle: 'Godown utilization and branch stock distribution.',
      category: 'Stock & Inventory',
      icon: LucideIcons.store,
    ),
    _ReportCardData(
      title: 'Dead Stock Register',
      subtitle: 'Slow-moving and zero-turnover items audit.',
      category: 'Stock & Inventory',
      icon: LucideIcons.xCircle,
    ),
  ];

  final List<_ReportCardData> _crmReports = const [
    _ReportCardData(
      title: 'Customer Statements',
      subtitle: 'Account-wise customer receivables and ledger history.',
      category: 'CRM & Parties',
      icon: LucideIcons.users,
    ),
    _ReportCardData(
      title: 'Supplier Statements',
      subtitle: 'Detailed vendor ledgers and settlement status.',
      category: 'CRM & Parties',
      icon: LucideIcons.store,
    ),
    _ReportCardData(
      title: 'Aging Report',
      subtitle: '30/60/90-day receivables and payables aging buckets.',
      category: 'CRM & Parties',
      icon: LucideIcons.calendar,
    ),
    _ReportCardData(
      title: 'Top Supplier Scorecard',
      subtitle: 'Supplier fulfillment reliability and spend ranking.',
      category: 'CRM & Parties',
      icon: LucideIcons.barChart2,
    ),
    _ReportCardData(
      title: 'Party Ledgers (All)',
      subtitle: 'Consolidated party balances across customers and vendors.',
      category: 'CRM & Parties',
      icon: LucideIcons.fileText,
    ),
  ];

  final List<_ReportCardData> _financeReports = const [
    _ReportCardData(
      title: 'Daily Book',
      subtitle: 'Chronological summary of all inward and outward cash flow.',
      category: 'Finance & Tax',
      icon: LucideIcons.calendar,
    ),
    _ReportCardData(
      title: 'All Transactions',
      subtitle: 'Detailed audit listing for every financial system event.',
      category: 'Finance & Tax',
      icon: LucideIcons.refreshCw,
    ),
    _ReportCardData(
      title: 'Trial Balance Report',
      subtitle: 'Double-entry compliance layout mapping debit and credit balances.',
      category: 'Finance & Tax',
      icon: LucideIcons.fileText,
    ),
    _ReportCardData(
      title: 'Profit & Loss',
      subtitle: 'Net income vs expenses analysis.',
      category: 'Finance & Tax',
      icon: LucideIcons.pieChart,
    ),
    _ReportCardData(
      title: 'Balance Sheet',
      subtitle: 'Business assets and liabilities snapshot.',
      category: 'Finance & Tax',
      icon: LucideIcons.briefcase,
    ),
    _ReportCardData(
      title: 'Sales Summary by HSN',
      subtitle: 'HSN/SAC tax group breakdowns for compliance archiving.',
      category: 'Finance & Tax',
      icon: LucideIcons.shieldCheck,
    ),
    _ReportCardData(
      title: 'GST Rate Report',
      subtitle: 'Detailed tax breakdowns mapped per individual GST slabs.',
      category: 'Finance & Tax',
      icon: LucideIcons.shieldCheck,
    ),
    _ReportCardData(
      title: 'Form No 27EQ Report',
      subtitle: 'Quarterly statement for TCS collection compliance.',
      category: 'Finance & Tax',
      icon: LucideIcons.award,
    ),
    _ReportCardData(
      title: 'TCS Receivable Audit',
      subtitle: 'Dynamic log of tax collected at source from sales.',
      category: 'Finance & Tax',
      icon: LucideIcons.building,
    ),
    _ReportCardData(
      title: 'TDS Receivable Matrix',
      subtitle: 'Statement of tax withheld by clients on invoice payouts.',
      category: 'Finance & Tax',
      icon: LucideIcons.arrowDownRight,
    ),
    _ReportCardData(
      title: 'TDS Payable Ledger',
      subtitle: 'Statement of tax deducted on supplier procurement dues.',
      category: 'Finance & Tax',
      icon: LucideIcons.arrowUpRight,
    ),
    _ReportCardData(
      title: 'GSTR-1 Report (Sales)',
      subtitle: 'Outward supplies dynamic tax summaries.',
      category: 'Finance & Tax',
      icon: LucideIcons.shieldCheck,
    ),
    _ReportCardData(
      title: 'GSTR-2 Report (Purchase)',
      subtitle: 'Inward supplies and purchase ITC reconciliation.',
      category: 'Finance & Tax',
      icon: LucideIcons.refreshCw,
    ),
    _ReportCardData(
      title: 'GSTR-3B Report (Liability)',
      subtitle: 'Monthly tax summary computation & cash dues.',
      category: 'Finance & Tax',
      icon: LucideIcons.fileText,
    ),
    _ReportCardData(
      title: 'GSTR-9 Report (Annual)',
      subtitle: 'Consolidated yearly settlement performance return.',
      category: 'Finance & Tax',
      icon: LucideIcons.award,
    ),
    _ReportCardData(
      title: 'Expense Category Audit',
      subtitle: 'Category-wise breakdown of overhead costs.',
      category: 'Finance & Tax',
      icon: LucideIcons.indianRupee,
    ),
    _ReportCardData(
      title: 'Cash Flow Statement',
      subtitle: 'Tracking inward & outward liquidity flow.',
      category: 'Finance & Tax',
      icon: LucideIcons.trendingUp,
    ),
  ];

  void _openReport(_ReportCardData card) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => ReportViewerDialog(
        title: card.title,
        subtitle: card.subtitle,
        category: card.category,
        icon: card.icon,
      ),
    );
  }

  String _csvEscape(String value) {
    final clean = value.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
    if (clean.contains(',') || clean.contains('"')) {
      return '"${clean.replaceAll('"', '""')}"';
    }
    return clean;
  }

  Future<void> _downloadCsv(_ReportCardData card) async {
    try {
      await ref.read(subscriptionAccessProvider).consume(
        BusinessQuota.reportExports,
        () => _copyCsv(card),
        record: (copied) => copied,
      );
    } on SubscriptionLimitException catch (error) {
      if (mounted) await showSubscriptionLimit(context, error);
    } catch (_) {
      if (mounted) {
        await showSubscriptionLimit(context, const SubscriptionLimitException(
          'Could not check report export usage. Try again.',
          showUpgrade: false,
        ));
      }
    }
  }

  Future<bool> _copyCsv(_ReportCardData card) async {
    final scope = ref.read(currentSubscriptionScopeProvider);
    final now = DateTime.now();
    final fromDate = DateTime(now.year, now.month, 1);
    final toDate = DateTime(now.year, now.month, now.day);
    try {
      final ds = await ref.read(reportsStateProvider.notifier).fetchReportDataset(
            title: card.title,
            subtitle: card.subtitle,
            category: card.category,
            icon: card.icon,
            fromDate: fromDate,
            toDate: toDate,
          );
      if (!mounted || scope != ref.read(currentSubscriptionScopeProvider)) return false;
      if (ds.rows.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ds.unavailableReason ?? 'No report data available to export for ${card.title}.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return false;
      }
      final buf = StringBuffer()..writeln(ds.columns.map(_csvEscape).join(','));
      for (final r in ds.rows) {
        final d = r.date != null ? r.date!.toIso8601String().split('T').first : '';
        final a = r.amount != null ? r.amount!.toStringAsFixed(2) : '—';
        buf.writeln([_csvEscape(r.col1), _csvEscape(r.col2), _csvEscape(d), _csvEscape(a)].join(','));
      }
      await Clipboard.setData(ClipboardData(text: buf.toString()));
      if (!mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${card.title} CSV (${ds.rows.length} rows) copied to clipboard.'),
          backgroundColor: _magenta,
          behavior: SnackBarBehavior.floating,
          width: 360,
        ),
      );
      return true;
    } on ReportsApiException catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: const Color(0xFFDC2626)),
      );
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      activeAccountProvider.select((a) => a.email.trim().toLowerCase()),
      (prev, next) {
        if (prev != next) {
          final branch = ref.read(selectedShowroomScopeProvider);
          ref.read(reportsStateProvider.notifier).resetForContext(
                accountKey: next,
                branchScope: branch,
              );
          ref.read(reportsStateProvider.notifier).loadDashboardSummary();
        }
      },
    );

    ref.listen<String>(selectedShowroomScopeProvider, (prev, next) {
      if (prev != next) {
        final email =
            ref.read(activeAccountProvider).email.trim().toLowerCase();
        ref.read(reportsStateProvider.notifier).resetForContext(
              accountKey: email,
              branchScope: next,
            );
        ref.read(reportsStateProvider.notifier).loadDashboardSummary();
      }
    });

    final state = ref.watch(reportsStateProvider);
    final summary = state.summary;
    final salesValue = state.isSummaryLoading && !summary.hasData
        ? '—'
        : formatReportInr(summary.totalSales);
    final purchasesValue = state.isSummaryLoading && !summary.hasData
        ? '—'
        : formatReportInr(summary.totalPurchases);
    final expensesValue = state.isSummaryLoading && !summary.hasData
        ? '—'
        : formatReportInr(summary.totalExpenses);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final isNarrow = w < 640;

          return SingleChildScrollView(
            padding: EdgeInsets.all(isNarrow ? 14 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Header
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _magenta,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.barChart2, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Business Reports',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Comprehensive analytical insights into every aspect of your enterprise operations.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 18),

                if (state.summaryError != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            state.summaryError!,
                            style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C), fontWeight: FontWeight.w600),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref.read(reportsStateProvider.notifier).loadDashboardSummary(forceRefresh: true),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ],
                // 2. 3 Summary KPI Cards
                if (isNarrow)
                  Column(
                    children: [
                      _kpiCard(
                        label: 'TOTAL SALES REVENUE',
                        value: salesValue,
                        icon: LucideIcons.trendingUp,
                        iconBg: _magentaSoft,
                        iconColor: _magenta,
                      ),
                      const SizedBox(height: 10),
                      _kpiCard(
                        label: 'TOTAL PURCHASING COST',
                        value: purchasesValue,
                        icon: LucideIcons.box,
                        iconBg: const Color(0xFFEFF6FF),
                        iconColor: const Color(0xFF2563EB),
                      ),
                      const SizedBox(height: 10),
                      _kpiCard(
                        label: 'TOTAL OPERATING EXPENSES',
                        value: expensesValue,
                        icon: LucideIcons.fileText,
                        iconBg: const Color(0xFFFEF2F2),
                        iconColor: const Color(0xFFDC2626),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: _kpiCard(
                          label: 'TOTAL SALES REVENUE',
                          value: salesValue,
                          icon: LucideIcons.trendingUp,
                          iconBg: _magentaSoft,
                          iconColor: _magenta,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _kpiCard(
                          label: 'TOTAL PURCHASING COST',
                          value: purchasesValue,
                          icon: LucideIcons.box,
                          iconBg: const Color(0xFFEFF6FF),
                          iconColor: const Color(0xFF2563EB),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _kpiCard(
                          label: 'TOTAL OPERATING EXPENSES',
                          value: expensesValue,
                          icon: LucideIcons.fileText,
                          iconBg: const Color(0xFFFEF2F2),
                          iconColor: const Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 18),

                // 3. Category Filter Pills Bar
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: List.generate(_tabs.length, (idx) {
                        final t = _tabs[idx];
                        final active = _activeTab == idx;
                        return Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: InkWell(
                            onTap: () => setState(() => _activeTab = idx),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                color: active ? _magenta : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    t.icon,
                                    size: 14,
                                    color: active ? Colors.white : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    t.label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: active ? Colors.white : const Color(0xFF475569),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // 4. Categorized Report Grids
                ..._buildSections(w),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _kpiCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSections(double width) {
    final sections = <({int tabIdx, String title, IconData icon, List<_ReportCardData> cards})>[
      (tabIdx: 1, title: 'Sales & Revenue', icon: LucideIcons.trendingUp, cards: _salesReports),
      (tabIdx: 2, title: 'Purchases', icon: LucideIcons.shoppingBag, cards: _purchasesReports),
      (tabIdx: 3, title: 'Stock & Inventory', icon: LucideIcons.box, cards: _stockReports),
      (tabIdx: 4, title: 'CRM & Parties', icon: LucideIcons.users, cards: _crmReports),
      (tabIdx: 5, title: 'Finance & Tax', icon: LucideIcons.fileText, cards: _financeReports),
    ];

    final visible = _activeTab == 0
        ? sections
        : sections.where((s) => s.tabIdx == _activeTab).toList();

    final crossAxisCount = width >= 980 ? 3 : (width >= 600 ? 2 : 1);

    return visible.map((sec) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_activeTab == 0) ...[
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: _magentaSoft,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(sec.icon, size: 13, color: _magenta),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    sec.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: sec.cards.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                mainAxisExtent: 164,
              ),
              itemBuilder: (_, idx) {
                final card = sec.cards[idx];
                return _ReportHubCard(
                  card: card,
                  onOpen: () => _openReport(card),
                  onDownload: () => _downloadCsv(card),
                );
              },
            ),
          ],
        ),
      );
    }).toList();
  }
}

class _ReportHubCard extends StatefulWidget {
  final _ReportCardData card;
  final VoidCallback onOpen;
  final VoidCallback onDownload;

  const _ReportHubCard({
    required this.card,
    required this.onOpen,
    required this.onDownload,
  });

  @override
  State<_ReportHubCard> createState() => _ReportHubCardState();
}

class _ReportHubCardState extends State<_ReportHubCard> {
  static const Color _magenta = Color(0xFFD61F69);
  static const Color _magentaSoft = Color(0xFFFDF2F8);

  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.card;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: widget.onOpen,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _hovered ? _magenta.withValues(alpha: 0.45) : const Color(0xFFE2E8F0),
            ),
            boxShadow: _hovered
                ? [BoxShadow(color: _magenta.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 4))]
                : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 1))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _magentaSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(c.icon, size: 16, color: _magenta),
              ),
              const SizedBox(height: 10),
              Text(
                c.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 3),
              Expanded(
                child: Text(
                  c.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.3),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'VIEW REPORT',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: _magenta, letterSpacing: 0.3),
                      ),
                      SizedBox(width: 4),
                      Icon(LucideIcons.chevronRight, size: 12, color: _magenta),
                    ],
                  ),
                  InkWell(
                    onTap: widget.onDownload,
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Icon(LucideIcons.download, size: 13, color: Color(0xFF64748B)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

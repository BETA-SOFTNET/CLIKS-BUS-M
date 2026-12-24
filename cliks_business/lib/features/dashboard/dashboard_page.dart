import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../subscription/models/route_access.dart';
import '../subscription/providers/subscription_provider.dart';
import '../../core/navigation/navigation_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart' as saas;
import '../../core/widgets/safe_currency_text.dart';
import '../../data/account_provider.dart';
import '../../data/models/payment_models.dart';
import '../../data/models/payment_transaction_models.dart';
import '../../data/repositories/payment_transaction_repository.dart';
import '../../data/repositories/payments_repository.dart';
import '../../models/account_model.dart';
import '../billing/expenses/models/expenses_models.dart';
import '../billing/expenses/repositories/expenses_repository.dart';
import '../billing/inventory_stock/models/stock_models.dart';
import '../billing/inventory_stock/providers/stocks_state_provider.dart';
import '../billing/providers/accounting_provider.dart';
import '../billing/reports/models/reports_models.dart';
import '../billing/reports/services/reports_api_service.dart';
import '../navigation/widgets/macos_showroom_menu_card.dart';
import '../../widgets/bento/bento.dart';
import 'widgets/configure_quick_actions_dialog.dart';
import 'widgets/customize_dashboard_layout_dialog.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  String _selectedTimeframe =
      'fy_2026_27'; // 'today', 'this_month', 'fy_2026_27', 'all_time', 'calendar'
  DateTime _fromDate = DateTime.now().subtract(const Duration(days: 12));
  DateTime _toDate = DateTime.now();

  List<CashFlowTransaction> _transactions = [];
  List<PaymentTransaction> _reportReceivables = [];
  List<PaymentTransaction> _reportPayables = [];
  List<Map<String, dynamic>> _topProducts = [];
  List<ExpenseApiRecord> _expenses = [];
  String? _selectedExpenseCategory;
  ReportsDashboardSummary? _dashboardSummary;
  bool _isLoadingData = false;
  bool _isQuickActionsExpanded = false;
  int _loadVersion = 0;

  String _apiPeriodFor(String tf) {
    switch (tf) {
      case 'today':
        return 'today';
      case 'this_month':
        return 'this_month';
      case 'all_time':
        return 'all_time';
      case 'calendar':
        return 'custom';
      case 'fy_2026_27':
      default:
        return 'financial_year';
    }
  }

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    final version = ++_loadVersion;
    if (mounted) setState(() => _isLoadingData = true);
    final apiPeriod = _apiPeriodFor(_selectedTimeframe);
    final activeEmail = ref.read(activeAccountProvider).email;
    final branchId = ref.read(selectedShowroomScopeProvider);
    try {
      final results = await Future.wait([
        ReportsApiService()
            .getDashboardSummary(
              accountEmail: activeEmail.isNotEmpty ? activeEmail : null,
              branchId: branchId,
              period: apiPeriod,
              fromDate: _selectedTimeframe == 'calendar'
                  ? _fmtIso(_fromDate)
                  : null,
              toDate: _selectedTimeframe == 'calendar'
                  ? _fmtIso(_toDate)
                  : null,
            )
            .catchError((_) => const ReportsDashboardSummary()),
        PaymentTransactionRepository.getTransactions().catchError(
          (_) => <CashFlowTransaction>[],
        ),
        PaymentsRepository.getPaymentReports().catchError(
          (_) => PaymentReports(
            receivables: const [],
            payables: const [],
            accounts: const [],
            overdueInvoices: const [],
          ),
        ),
        ReportsApiService()
            .getTopProducts(
              accountEmail: activeEmail.isNotEmpty ? activeEmail : null,
              branchId: branchId,
              period: apiPeriod,
            )
            .catchError((_) => <Map<String, dynamic>>[]),
        ExpensesRepository()
            .getExpenses(
              accountEmail: activeEmail.isNotEmpty ? activeEmail : null,
              branchId: branchId,
            )
            .catchError((_) => <ExpenseApiRecord>[]),
      ]);
      if (version != _loadVersion || !mounted) return;
      final summary = results[0] as ReportsDashboardSummary;
      final txList = results[1] as List<CashFlowTransaction>;
      final reports = results[2] as PaymentReports;
      final topProducts = results[3] as List<Map<String, dynamic>>;
      final expenses = results[4] as List<ExpenseApiRecord>;
      setState(() {
        if (summary.hasData) {
          _dashboardSummary = summary;
        }
        _transactions = txList;
        _reportReceivables = reports.receivables;
        _reportPayables = reports.payables;
        _topProducts = topProducts;
        _expenses = expenses;
        _selectedExpenseCategory = null;
        _isLoadingData = false;
      });
    } catch (_) {
      if (version == _loadVersion && mounted) {
        setState(() => _isLoadingData = false);
      }
    }
  }

  String _fmtIso(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _fmtDisplayDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final m = d.month.toString().padLeft(2, '0');
    final y = d.year.toString().padLeft(4, '0');
    return '$day/$m/$y';
  }

  String get _periodLabel {
    switch (_selectedTimeframe) {
      case 'today':
        return 'Today';
      case 'this_month':
        return 'This Month';
      case 'all_time':
        return 'All Time';
      case 'calendar':
        return '${_fmtIso(_fromDate)} to ${_fmtIso(_toDate)}';
      case 'fy_2026_27':
      default:
        return 'FY 2026-27';
    }
  }

  bool _isInTimeframe(DateTime? dt, String tf) {
    if (tf == 'all_time') return true;
    if (dt == null) return tf == 'fy_2026_27';
    final local = dt.toLocal();
    final now = DateTime.now();
    switch (tf) {
      case 'today':
        return local.year == now.year &&
            local.month == now.month &&
            local.day == now.day;
      case 'this_month':
        return local.year == now.year && local.month == now.month;
      case 'fy_2026_27':
        final fyStart = DateTime(2026, 4, 1);
        final fyEnd = DateTime(2027, 3, 31, 23, 59, 59);
        return !local.isBefore(fyStart) && !local.isAfter(fyEnd);
      case 'calendar':
        final start = DateTime(_fromDate.year, _fromDate.month, _fromDate.day);
        final end = DateTime(
          _toDate.year,
          _toDate.month,
          _toDate.day,
          23,
          59,
          59,
        );
        return !local.isBefore(start) && !local.isAfter(end);
      default:
        return true;
    }
  }

  DateTime? _parseAccountingDate(String raw) {
    final parts = raw.split('-');
    if (parts.length == 3) {
      final d = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final y = int.tryParse(parts[2]);
      if (d != null && m != null && y != null) {
        return y > 100 ? DateTime(y, m, d) : DateTime(d, m, y);
      }
    }
    return DateTime.tryParse(raw);
  }

  ({double sales, double purchases, double expenses, double netProfit})
  _computeMetrics(String tf, List<AccountingEntry> accountingEntries) {
    final summary = _dashboardSummary;
    if (summary != null && summary.hasData) {
      final apiKey = _apiPeriodFor(tf);
      final bd = summary.breakdown[apiKey];
      if (bd != null) {
        return (
          sales: bd.sales,
          purchases: bd.purchases,
          expenses: bd.expenses,
          netProfit: bd.netProfit,
        );
      }
      if (summary.activePeriod == apiKey ||
          (summary.activePeriod == null && tf == _selectedTimeframe)) {
        final s = summary.totalSales ?? 0.0;
        final p = summary.totalPurchases ?? 0.0;
        final e = summary.totalExpenses ?? 0.0;
        final np = summary.netProfit ?? (s - p - e);
        return (sales: s, purchases: p, expenses: e, netProfit: np);
      }
    }

    double sales = 0.0;
    double purchases = 0.0;
    double expenses = 0.0;

    if (_transactions.isNotEmpty) {
      for (final tx in _transactions) {
        final dt = tx.date ?? tx.createdAt;
        if (!_isInTimeframe(dt, tf)) continue;
        if (tx.isIncome) {
          sales += tx.amount;
        } else {
          final cat = (tx.category ?? '').toLowerCase();
          final title = (tx.title ?? '').toLowerCase();
          final desc = (tx.description ?? '').toLowerCase();
          if (cat.contains('purchase') ||
              cat.contains('procurement') ||
              cat.contains('vendor') ||
              cat.contains('supplier') ||
              title.contains('po ') ||
              desc.contains('po ') ||
              desc.contains('procurement')) {
            purchases += tx.amount;
          } else {
            expenses += tx.amount;
          }
        }
      }
    } else {
      for (final r in _reportReceivables) {
        if (!_isInTimeframe(r.createdAt, tf)) continue;
        sales += r.amount;
      }
      for (final p in _reportPayables) {
        if (!_isInTimeframe(p.createdAt, tf)) continue;
        purchases += p.amount;
      }
    }

    for (final entry in accountingEntries) {
      final dt = _parseAccountingDate(entry.date);
      if (!_isInTimeframe(dt, tf)) continue;
      if (entry.entryType == 'Income / Sales') {
        sales += entry.amount;
      } else if (entry.entryType == 'Expense') {
        expenses += entry.amount;
      }
    }

    return (
      sales: sales,
      purchases: purchases,
      expenses: expenses,
      netProfit: sales - purchases - expenses,
    );
  }

  String _formatIndianCurrency(double val) {
    return SafeCurrencyFormatter.formatIndian(val, withSymbol: false);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
      if (prev?.email != next.email) {
        _loadDashboardData();
      }
    });
    ref.listen<String>(selectedShowroomScopeProvider, (prev, next) {
      if (prev != next) {
        _loadDashboardData();
      }
    });

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 700;
    final isTablet = screenWidth >= 700 && screenWidth < 1000;
    final isDesktop = screenWidth >= 1000;
    final isCompactMobile = isMobile && screenWidth < 400;

    final activeIds = ref.watch(dashboardShortcutsProvider);
    final limits = ref.watch(currentSubscriptionLimitsProvider).valueOrNull;
    final activeShortcuts = allDashboardShortcuts.where((s) {
      if (!activeIds.contains(s.id)) return false;
      if (limits == null) return true;
      return canAccessRoute(limits, s.route);
    }).toList();
    final accountingEntries = ref.watch(accountingEntriesProvider);
    final metrics = _computeMetrics(_selectedTimeframe, accountingEntries);
    final dashboardModules = ref.watch(dashboardLayoutProvider);
    final visibleModules = dashboardModules.where((m) => m.isVisible).toList();

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground, // #F8FAFC
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ─── 1. TOP BUSINESS OVERVIEW HEADER (Reference 1) ───
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isCompactMobile ? 12 : (isMobile ? 14 : 24),
                isCompactMobile ? 8 : (isMobile ? 12 : 20),
                isCompactMobile ? 12 : (isMobile ? 14 : 24),
                0,
              ),
              child: _buildBusinessOverviewHeader(context, isMobile),
            ),
          ),

          SliverToBoxAdapter(
            child: SizedBox(height: isMobile ? 10 : 18),
          ),

          if (visibleModules.isEmpty)
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: isCompactMobile ? 12 : (isMobile ? 14 : 24),
              ),
              sliver: SliverToBoxAdapter(
                child: _buildNoModulesVisibleCard(context, isMobile),
              ),
            )
          else
            ..._buildOrderedDashboardSlivers(
              context: context,
              ref: ref,
              visibleModules: visibleModules,
              activeShortcuts: activeShortcuts,
              accountingEntries: accountingEntries,
              metrics: metrics,
              isMobile: isMobile,
              isTablet: isTablet,
              isDesktop: isDesktop,
              isCompactMobile: isCompactMobile,
              screenWidth: screenWidth,
            ),

          SliverToBoxAdapter(
            child: SizedBox(
              height: isMobile ? MediaQuery.of(context).padding.bottom + 96 : 36,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildOrderedDashboardSlivers({
    required BuildContext context,
    required WidgetRef ref,
    required List<DashboardModuleConfig> visibleModules,
    required List<QuickActionItem> activeShortcuts,
    required List<AccountingEntry> accountingEntries,
    required ({
      double sales,
      double purchases,
      double expenses,
      double netProfit,
    }) metrics,
    required bool isMobile,
    required bool isTablet,
    required bool isDesktop,
    required bool isCompactMobile,
    required double screenWidth,
  }) {
    final slivers = <Widget>[];
    final horizontalPad = isCompactMobile ? 12.0 : (isMobile ? 14.0 : 24.0);
    final gap = isMobile ? 8.0 : 22.0;

    for (int i = 0; i < visibleModules.length; i++) {
      final mod = visibleModules[i];

      // On desktop, pair Sales Performance Analytics & Expense Distribution side-by-side
      // when both are visible and adjacent (or separated only by Top Products? Keep exact order).
      if (isDesktop &&
          i + 1 < visibleModules.length &&
          ((mod.id == DashboardModuleId.salesPerformanceAnalytics &&
                  visibleModules[i + 1].id ==
                      DashboardModuleId.expenseDistributionBreakdown) ||
              (mod.id == DashboardModuleId.expenseDistributionBreakdown &&
                  visibleModules[i + 1].id ==
                      DashboardModuleId.salesPerformanceAnalytics))) {
        final salesFirst =
            mod.id == DashboardModuleId.salesPerformanceAnalytics;
        slivers.add(
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            sliver: SliverToBoxAdapter(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: salesFirst
                    ? [
                        Expanded(
                          flex: 3,
                          child: _buildSalesPerformanceCard(
                            context,
                            metrics.sales,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 2,
                          child: _buildExpenseDistributionCard(
                            context,
                            ref,
                            isCompactMobile,
                          ),
                        ),
                      ]
                    : [
                        Expanded(
                          flex: 2,
                          child: _buildExpenseDistributionCard(
                            context,
                            ref,
                            isCompactMobile,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 3,
                          child: _buildSalesPerformanceCard(
                            context,
                            metrics.sales,
                          ),
                        ),
                      ],
              ),
            ),
          ),
        );
        i++; // consumed next module
      } else {
        switch (mod.id) {
          case DashboardModuleId.financialKpiOverview:
            slivers.add(
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                sliver: SliverToBoxAdapter(
                  child: _buildMetricCards(
                    context,
                    ref,
                    isMobile,
                    isTablet,
                    isDesktop,
                    isCompactMobile,
                    metrics,
                  ),
                ),
              ),
            );
            if (!isMobile) {
              slivers.add(
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      16,
                      horizontalPad,
                      0,
                    ),
                    child: _buildSalesTimeframeInfoBar(
                      isMobile,
                      accountingEntries,
                    ),
                  ),
                ),
              );
            }
            break;
          case DashboardModuleId.quickActionCenter:
            slivers.add(
              _buildQuickActionCenterSliver(
                context: context,
                ref: ref,
                activeShortcuts: activeShortcuts,
                isMobile: isMobile,
                isCompactMobile: isCompactMobile,
                screenWidth: screenWidth,
              ),
            );
            break;
          case DashboardModuleId.salesPerformanceAnalytics:
            slivers.add(
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                sliver: SliverToBoxAdapter(
                  child: _buildSalesPerformanceCard(context, metrics.sales),
                ),
              ),
            );
            break;
          case DashboardModuleId.topPerformingProducts:
            slivers.add(
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                sliver: SliverToBoxAdapter(
                  child: _buildTopPerformingProductsCard(
                    context,
                    ref,
                    isCompactMobile,
                  ),
                ),
              ),
            );
            break;
          case DashboardModuleId.expenseDistributionBreakdown:
            slivers.add(
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                sliver: SliverToBoxAdapter(
                  child: _buildExpenseDistributionCard(
                    context,
                    ref,
                    isCompactMobile,
                  ),
                ),
              ),
            );
            break;
        }
      }

      if (i < visibleModules.length - 1) {
        slivers.add(SliverToBoxAdapter(child: SizedBox(height: gap)));
      }
    }

    return slivers;
  }

  Widget _buildNoModulesVisibleCard(BuildContext context, bool isMobile) {
    return CustomPaint(
      painter: _DashedBorderPainter(
        color: const Color(0xFFCBD5E1),
        borderRadius: 18,
        dashLength: 6.0,
        spaceLength: 5.0,
        strokeWidth: 1.2,
      ),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 20 : 32,
          vertical: isMobile ? 36 : 56,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFDCF2E4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                LucideIcons.slidersHorizontal,
                size: 22,
                color: Color(0xFF166534),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No Modules Visible',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(
                'All dashboard modules are currently hidden. Customize your layout to enable KPIs, analytics, and shortcuts.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: const Color(0xFF64748B),
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => const CustomizeDashboardLayoutDialog(),
                );
              },
              icon: const Icon(
                LucideIcons.slidersHorizontal,
                size: 14,
                color: Colors.white,
              ),
              label: Text(
                'Customize Dashboard',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F5B2E),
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
          ],
        ),
      ),
    );
  }

  Widget _buildBusinessOverviewHeader(BuildContext context, bool isMobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 22,
        vertical: isMobile ? 10 : 18,
      ),
      decoration: BoxDecoration(
        color: const Color(
          0xFFF0FDF4,
        ), // Mint/light green background (Reference 1)
        borderRadius: BorderRadius.circular(isMobile ? 14 : 16),
        border: Border.all(color: const Color(0xFFDCF2E4), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06166534),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (isMobile || constraints.maxWidth < 880) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeaderTitleSection(isMobile: isMobile),
                SizedBox(height: isMobile ? 8 : 10),
                _buildHeaderControlsSection(context, isMobile: isMobile),
              ],
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _buildHeaderTitleSection()),
              const SizedBox(width: 16),
              Flexible(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _buildHeaderControlsSection(context),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeaderTitleSection({bool isMobile = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              'Business Overview',
              style: TextStyle(
                fontSize: isMobile ? 17.5 : 22,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F5B2E),
                letterSpacing: -0.4,
              ),
            ),
            if (_isLoadingData)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF166534),
                ),
              ),
          ],
        ),
        if (!isMobile) ...[
          const SizedBox(height: 3),
          const Text(
            'Monitor your enterprise performance and operations.',
            style: TextStyle(
              fontSize: 12.5,
              color: Color(0xFF64748B),
              height: 1.25,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHeaderControlsSection(
    BuildContext context, {
    bool isMobile = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final timeframeItems = [
      ('today', 'Today', null),
      ('this_month', 'This Month', null),
      ('fy_2026_27', 'FY 2026-27', null),
      ('all_time', 'All Time', null),
      ('calendar', 'Calendar', LucideIcons.calendar),
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (isMobile)
          PopupMenuButton<String>(
            tooltip: 'Dashboard timeframe',
            initialValue: _selectedTimeframe,
            onSelected: (value) {
              setState(() => _selectedTimeframe = value);
              _loadDashboardData();
            },
            itemBuilder: (context) => timeframeItems
                .map(
                  (item) => PopupMenuItem(value: item.$1, child: Text(item.$2)),
                )
                .toList(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111827) : Colors.white,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFCCE6D8),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.calendarDays,
                    size: 15,
                    color: isDark
                        ? const Color(0xFF4ADE80)
                        : const Color(0xFF166534),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    timeframeItems
                        .firstWhere((item) => item.$1 == _selectedTimeframe)
                        .$2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? const Color(0xFFF8FAFC)
                          : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    LucideIcons.chevronDown,
                    size: 14,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF475569),
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111827) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF1F2937)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Wrap(
              spacing: 2,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: timeframeItems.map((item) {
                final key = item.$1;
                final label = item.$2;
                final icon = item.$3;
                final isSelected = _selectedTimeframe == key;
                return InkWell(
                  onTap: () {
                    setState(() => _selectedTimeframe = key);
                    _loadDashboardData();
                  },
                  borderRadius: BorderRadius.circular(7),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF0F5B2E)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon(
                            icon,
                            size: 13,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF475569),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

        // Custom Date Range Picker Bar when Calendar is active (Image 3)
        if (_selectedTimeframe == 'calendar')
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _fromDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) {
                      setState(() {
                        _fromDate = picked;
                        if (_toDate.isBefore(_fromDate)) _toDate = _fromDate;
                      });
                      _loadDashboardData();
                    }
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'From:',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _fmtDisplayDate(_fromDate),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              LucideIcons.calendar,
                              size: 12,
                              color: Color(0xFF475569),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _toDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) {
                      setState(() {
                        _toDate = picked;
                        if (_fromDate.isAfter(_toDate)) _fromDate = _toDate;
                      });
                      _loadDashboardData();
                    }
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'To:',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _fmtDisplayDate(_toDate),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              LucideIcons.calendar,
                              size: 12,
                              color: Color(0xFF475569),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

        // Customise Dashboard Button (Images 2 & 3)
        ElevatedButton.icon(
          onPressed: () {
            showDialog(
              context: context,
              builder: (context) => const CustomizeDashboardLayoutDialog(),
            );
          },
          icon: const Icon(
            LucideIcons.slidersHorizontal,
            size: 14,
            color: Colors.white,
          ),
          label: Text(
            isMobile ? 'Customise' : 'Customise Dashboard',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: Colors.white,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0F5B2E),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 12 : 14,
              vertical: 10,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSalesTimeframeInfoBar(
    bool isMobile,
    List<AccountingEntry> accountingEntries,
  ) {
    final todaySales = _computeMetrics('today', accountingEntries).sales;
    final monthSales = _computeMetrics('this_month', accountingEntries).sales;
    final fySales = _computeMetrics('fy_2026_27', accountingEntries).sales;
    final allTimeSales = _computeMetrics('all_time', accountingEntries).sales;
    final customSales = _computeMetrics('calendar', accountingEntries).sales;

    Widget buildPair(String label, double amt) {
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
            TextSpan(
              text: '₹${_formatIndianCurrency(amt)}',
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 16,
        vertical: isMobile ? 8 : 11,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(LucideIcons.clock, size: 14, color: Color(0xFF64748B)),
              const Text(
                'Sales By Timeframe:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Text(
                  'Viewing: $_periodLabel',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F5B2E),
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              buildPair('Today', todaySales),
              const Text('•', style: TextStyle(color: Color(0xFFCBD5E1))),
              buildPair('This Month', monthSales),
              const Text('•', style: TextStyle(color: Color(0xFFCBD5E1))),
              buildPair('FY 2026-27', fySales),
              const Text('•', style: TextStyle(color: Color(0xFFCBD5E1))),
              buildPair('All Time', allTimeSales),
              if (_selectedTimeframe == 'calendar') ...[
                const Text('•', style: TextStyle(color: Color(0xFFCBD5E1))),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Custom: ',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF0F5B2E),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(
                        text: '₹${_formatIndianCurrency(customSales)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF0F5B2E),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCards(
    BuildContext context,
    WidgetRef ref,
    bool isMobile,
    bool isTablet,
    bool isDesktop,
    bool isCompactMobile,
    ({double sales, double purchases, double expenses, double netProfit})
    metrics,
  ) {
    if (isMobile) {
      return _buildCompactMobileMetricCards(ref, metrics);
    }

    final period = _periodLabel;

    final revenueCard = _buildOverviewKpiCard(
      label: 'Sales Revenue ($period)',
      value: '₹${_formatIndianCurrency(metrics.sales)}',
      periodBadge: period,
      icon: LucideIcons.trendingUp,
      iconColor: const Color(0xFF059669),
      iconBg: const Color(0xFFECFDF5),
      onTap: () =>
          ref.read(navigationProvider.notifier).setRoute(AppRoute.sales),
    );

    final purchasesCard = _buildOverviewKpiCard(
      label: 'Purchases ($period)',
      value: '₹${_formatIndianCurrency(metrics.purchases)}',
      periodBadge: period,
      icon: LucideIcons.shoppingCart,
      iconColor: const Color(0xFF2563EB),
      iconBg: const Color(0xFFEFF6FF),
      onTap: () =>
          ref.read(navigationProvider.notifier).setRoute(AppRoute.purchase),
    );

    final expensesCard = _buildOverviewKpiCard(
      label: 'Expenses ($period)',
      value: '₹${_formatIndianCurrency(metrics.expenses)}',
      periodBadge: period,
      icon: LucideIcons.receipt,
      iconColor: const Color(0xFFD97706),
      iconBg: const Color(0xFFFEF3C7),
      onTap: () =>
          ref.read(navigationProvider.notifier).setRoute(AppRoute.expenses),
    );

    final netProfitCard = _buildOverviewKpiCard(
      label: 'Est. Net Profit ($period)',
      value: '₹${_formatIndianCurrency(metrics.netProfit)}',
      periodBadge: period,
      icon: LucideIcons.arrowUpRight,
      iconColor: const Color(0xFF059669),
      iconBg: const Color(0xFFECFDF5),
      onTap: () =>
          ref.read(navigationProvider.notifier).setRoute(AppRoute.accounting),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;

        // Single column for narrow viewports
        if (isMobile || availableWidth < 600) {
          return Column(
            children: [
              revenueCard,
              const SizedBox(height: 12),
              purchasesCard,
              const SizedBox(height: 12),
              expensesCard,
              const SizedBox(height: 12),
              netProfitCard,
            ],
          );
        }

        // 2x2 grid when space is constrained (e.g. tablet or desktop with side panel open)
        if (isTablet || availableWidth < 1050) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: revenueCard),
                  const SizedBox(width: 14),
                  Expanded(child: purchasesCard),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: expensesCard),
                  const SizedBox(width: 14),
                  Expanded(child: netProfitCard),
                ],
              ),
            ],
          );
        }

        // 4 columns in 1 row for spacious desktops
        return Row(
          children: [
            Expanded(child: revenueCard),
            const SizedBox(width: 14),
            Expanded(child: purchasesCard),
            const SizedBox(width: 14),
            Expanded(child: expensesCard),
            const SizedBox(width: 14),
            Expanded(child: netProfitCard),
          ],
        );
      },
    );
  }

  Widget _buildOverviewKpiCard({
    required String label,
    required String value,
    required String periodBadge,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required VoidCallback onTap,
  }) {
    return saas.AppCard(
      topAccentColor: iconColor,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: iconColor, size: 17),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.softRevenueTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    periodBadge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F5B2E),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          SafeCurrencyText(
            formattedText: value,
            style: GoogleFonts.inter(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: -0.6,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactMobileMetricCards(
    WidgetRef ref,
    ({double sales, double purchases, double expenses, double netProfit})
    metrics,
  ) {
    return Column(
      children: [
        // Hero Sales Revenue card with gradient & Net Profit pill
        Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: () =>
                ref.read(navigationProvider.notifier).setRoute(AppRoute.sales),
            borderRadius: BorderRadius.circular(16),
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF14532D), Color(0xFF0F3D21)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF14532D).withValues(alpha: 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                LucideIcons.trendingUp,
                                color: Colors.white,
                                size: 15,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Sales Revenue',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _periodLabel,
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(
                        child: SafeCurrencyText(
                          formattedText:
                              '₹${_formatIndianCurrency(metrics.sales)}',
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.6,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFF4ADE80)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            'Net: ₹${_formatIndianCurrency(metrics.netProfit)}',
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFBBF7D0),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildMobileMetric(
                label: 'Purchases',
                value: metrics.purchases,
                icon: LucideIcons.shoppingCart,
                iconColor: const Color(0xFF2563EB),
                iconBackground: const Color(0xFFEFF6FF),
                onTap: () => ref
                    .read(navigationProvider.notifier)
                    .setRoute(AppRoute.purchase),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMobileMetric(
                label: 'Expenses',
                value: metrics.expenses,
                icon: LucideIcons.banknote,
                iconColor: const Color(0xFFC2410C),
                iconBackground: const Color(0xFFFFF7ED),
                onTap: () => ref
                    .read(navigationProvider.notifier)
                    .setRoute(AppRoute.expenses),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileMetric({
    required String label,
    required double value,
    required IconData icon,
    required Color iconColor,
    required Color iconBackground,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    final foreground = primary ? Colors.white : AppColors.darkText;
    return Material(
      color: primary ? const Color(0xFF14532D) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: primary ? Colors.transparent : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: iconBackground,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: iconColor, size: 14),
                  ),
                  const SizedBox(width: 6),
                  if (primary)
                    Flexible(
                      child: Text(
                        _periodLabel,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFDCFCE7),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  Icon(
                    LucideIcons.arrowUpRight,
                    size: 14,
                    color: primary
                        ? const Color(0xFFDCFCE7)
                        : AppColors.secondaryText,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: primary
                      ? const Color(0xFFDCFCE7)
                      : AppColors.secondaryText,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '₹${_formatIndianCurrency(value)}',
                  style: GoogleFonts.inter(
                    color: foreground,
                    fontSize: primary ? 24 : 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionCenterSliver({
    required BuildContext context,
    required WidgetRef ref,
    required List<QuickActionItem> activeShortcuts,
    required bool isMobile,
    required bool isCompactMobile,
    required double screenWidth,
  }) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(
        horizontal: isCompactMobile ? 12 : (isMobile ? 14 : 24),
      ),
      sliver: SliverToBoxAdapter(
        child: (isMobile
                ? _buildMobileQuickActionCenter(
                    context,
                    ref,
                    activeShortcuts,
                    isCompactMobile,
                    screenWidth,
                  )
                : BentoCard(
                    title: 'Quick Action Center',
                    subtitle:
                        'Rapid navigation to essential business tasks & workflows',
                    icon: LucideIcons.zap,
                    iconColor: const Color(0xFF166534),
                    iconBackgroundColor: const Color(0xFFDCF2E4),
                    padding: const EdgeInsets.all(20),
                    trailing: InkWell(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) =>
                              const ConfigureQuickActionsDialog(),
                        );
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFFA7F3D0),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.plus,
                              size: 13,
                              color: Color(0xFF166534),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Manage Shortcuts',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF166534),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ...activeShortcuts.map(
                          (shortcut) => BentoActionCard(
                            label: shortcut.label,
                            icon: shortcut.icon,
                            color: shortcut.color,
                            onTap: () {
                              ref
                                  .read(navigationProvider.notifier)
                                  .setRoute(shortcut.route);
                            },
                          ),
                        ),
                        _ManageShortcutsDashedButton(
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (context) =>
                                  const ConfigureQuickActionsDialog(),
                            );
                          },
                        ),
                      ],
                    ),
                  ))
            .animate()
            .fadeIn(
              duration: 400.ms,
              delay: 150.ms,
              curve: Curves.easeOut,
            )
            .slideY(begin: 0.03, end: 0, curve: Curves.easeOut),
      ),
    );
  }

  Widget _buildMobileQuickActionCenter(
    BuildContext context,
    WidgetRef ref,
    List<QuickActionItem> activeShortcuts,
    bool isCompactMobile,
    double screenWidth,
  ) {
    final crossAxisCount = screenWidth < 330 ? 3 : 4;
    final collapsedCount = crossAxisCount * 2;
    final hasOverflow = activeShortcuts.length > collapsedCount;
    final visibleShortcuts = (!hasOverflow || _isQuickActionsExpanded)
        ? activeShortcuts
        : activeShortcuts.take(collapsedCount).toList();

    final rows = <Widget>[];
    for (int i = 0; i < visibleShortcuts.length; i += crossAxisCount) {
      final rowChildren = <Widget>[];
      for (int col = 0; col < crossAxisCount; col++) {
        final idx = i + col;
        if (idx < visibleShortcuts.length) {
          final shortcut = visibleShortcuts[idx];
          rowChildren.add(
            Expanded(
              child: _MobileQuickActionTile(
                label: shortcut.label,
                icon: shortcut.icon,
                color: shortcut.color,
                isCompact: isCompactMobile,
                onTap: () {
                  ref.read(navigationProvider.notifier).setRoute(shortcut.route);
                },
              ),
            ),
          );
        } else {
          rowChildren.add(const Expanded(child: SizedBox.shrink()));
        }
        if (col < crossAxisCount - 1) {
          rowChildren.add(SizedBox(width: isCompactMobile ? 4 : 6));
        }
      }
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: rowChildren,
        ),
      );
      if (i + crossAxisCount < visibleShortcuts.length) {
        rows.add(SizedBox(height: isCompactMobile ? 10 : 12));
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.all(isCompactMobile ? 12 : 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Single-line compact mobile header
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCF2E4),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  LucideIcons.zap,
                  size: 16,
                  color: Color(0xFF166534),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Quick Action Center',
                  style: GoogleFonts.inter(
                    fontSize: isCompactMobile ? 14 : 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkText,
                    letterSpacing: -0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => const ConfigureQuickActionsDialog(),
                    );
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompactMobile ? 9 : 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.slidersHorizontal,
                          size: 12,
                          color: Color(0xFF166534),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Manage',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF166534),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isCompactMobile ? 12 : 14),
          if (visibleShortcuts.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No shortcuts selected. Tap Manage to add actions.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
            )
          else
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Column(mainAxisSize: MainAxisSize.min, children: rows),
            ),
          if (hasOverflow) ...[
            const SizedBox(height: 12),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() {
                    _isQuickActionsExpanded = !_isQuickActionsExpanded;
                  });
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _isQuickActionsExpanded
                            ? 'Show less'
                            : 'Show all ${activeShortcuts.length} actions',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF166534),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        _isQuickActionsExpanded
                            ? LucideIcons.chevronUp
                            : LucideIcons.chevronDown,
                        size: 14,
                        color: const Color(0xFF166534),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSalesPerformanceCard(
    BuildContext context,
    double aggregatedSales,
  ) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthlyValues = List<double>.filled(12, 0.0);
    if (_transactions.isNotEmpty) {
      for (final tx in _transactions) {
        if (!tx.isIncome) continue;
        final dt = tx.date ?? tx.createdAt;
        if (dt != null) {
          monthlyValues[dt.month - 1] += tx.amount;
        }
      }
    } else {
      for (final r in _reportReceivables) {
        final dt = r.createdAt;
        if (dt != null) {
          monthlyValues[dt.month - 1] += r.amount;
        }
      }
    }
    final peak = monthlyValues.reduce((a, b) => a > b ? a : b);
    final maxY = peak > 0 ? peak * 1.2 : 1000.0;

    return BentoChartCard(
      title: 'Sales Performance Analytics',
      subtitle: 'Interactive monthly sales aggregation graph & revenue trends',
      metricLabel: 'Aggregated Turnover',
      metricValue: '₹${_formatIndianCurrency(aggregatedSales)}',
      changePercentage: _periodLabel,
      xLabels: months,
      values: monthlyValues,
      maxY: maxY,
      lineColor: const Color(0xFF166534),
      gradientStartColor: const Color(0xFFDCF2E4),
    );
  }

  static const List<Color> _expensePalette = [
    Color(0xFF166534),
    Color(0xFF22C55E),
    Color(0xFF15803D),
    Color(0xFF4ADE80),
    Color(0xFF86EFAC),
    Color(0xFF10B981),
  ];

  List<ExpenseApiRecord> get _timeframeExpenses {
    return _expenses.where((e) {
      final dt = _parseAccountingDate(e.date);
      return _isInTimeframe(dt, _selectedTimeframe);
    }).toList();
  }

  Widget _buildExpenseDistributionCard(
    BuildContext context,
    WidgetRef ref, [
    bool isCompactMobile = false,
  ]) {
    final timeframeExpenses = _timeframeExpenses;
    final grouped = <String, double>{};
    double totalExpense = 0.0;
    for (final exp in timeframeExpenses) {
      final cat =
          exp.category.trim().isEmpty ? 'Uncategorized' : exp.category.trim();
      final amt = exp.totalPaid < 0 ? 0.0 : exp.totalPaid;
      grouped[cat] = (grouped[cat] ?? 0.0) + amt;
      totalExpense += amt;
    }

    final sortedEntries = grouped.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final slices = <_ExpenseDonutSlice>[];
    for (var i = 0; i < sortedEntries.length; i++) {
      final entry = sortedEntries[i];
      final pct = totalExpense > 0 ? (entry.value / totalExpense) * 100.0 : 0.0;
      slices.add(
        _ExpenseDonutSlice(
          category: entry.key,
          amount: entry.value,
          percentage: pct,
          color: _expensePalette[i % _expensePalette.length],
        ),
      );
    }

    final selectedSlice = _selectedExpenseCategory == null
        ? null
        : slices
            .where((s) => s.category == _selectedExpenseCategory)
            .firstOrNull;

    return BentoCard(
      title: 'Expense Distribution',
      subtitle: isCompactMobile
          ? null
          : 'Expense allocation grouped by categories.',
      icon: LucideIcons.pieChart,
      iconColor: const Color(0xFFEA580C),
      iconBackgroundColor: const Color(0xFFFFF7ED),
      padding: EdgeInsets.all(isCompactMobile ? 12 : 24),
      trailing: InkWell(
        onTap: _openExpenseVouchersModal,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompactMobile ? 8 : 10,
            vertical: isCompactMobile ? 4 : 6,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Inspect Vouchers (${timeframeExpenses.length})',
                style: GoogleFonts.inter(
                  fontSize: isCompactMobile ? 10.5 : 11.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFB45309),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                LucideIcons.externalLink,
                size: 12,
                color: Color(0xFFB45309),
              ),
            ],
          ),
        ),
      ),
      child: timeframeExpenses.isEmpty
          ? Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: isCompactMobile ? 12 : 20,
                vertical: isCompactMobile ? 16 : 28,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: isCompactMobile ? 36 : 50,
                    height: isCompactMobile ? 36 : 50,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      LucideIcons.receipt,
                      size: isCompactMobile ? 18 : 24,
                      color: const Color(0xFFEA580C),
                    ),
                  ),
                  SizedBox(height: isCompactMobile ? 10 : 14),
                  Text(
                    'No Expense Data Logged',
                    style: GoogleFonts.inter(
                      fontSize: isCompactMobile ? 13 : 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1F2937),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Record operational business expenses to view your category distribution matrix and overhead audits.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: isCompactMobile ? 11 : 12,
                      color: const Color(0xFF6B7280),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                const SizedBox(height: 6),
                Center(
                  child: GestureDetector(
                    onTapUp: (details) {
                      final boxSize = isCompactMobile ? 148.0 : 168.0;
                      final center = Offset(boxSize / 2, boxSize / 2);
                      final dx = details.localPosition.dx - center.dx;
                      final dy = details.localPosition.dy - center.dy;
                      final dist = math.sqrt(dx * dx + dy * dy);
                      final outerR = boxSize / 2;
                      final innerR = outerR - (isCompactMobile ? 22 : 26);
                      if (dist < innerR || dist > outerR || totalExpense <= 0) {
                        setState(() => _selectedExpenseCategory = null);
                        return;
                      }
                      var angle = math.atan2(dy, dx) + math.pi / 2;
                      if (angle < 0) angle += 2 * math.pi;
                      final targetFraction = angle / (2 * math.pi);
                      double accum = 0.0;
                      for (final s in slices) {
                        final frac = s.amount / totalExpense;
                        if (targetFraction >= accum &&
                            targetFraction <= accum + frac) {
                          setState(() {
                            _selectedExpenseCategory =
                                _selectedExpenseCategory == s.category
                                    ? null
                                    : s.category;
                          });
                          return;
                        }
                        accum += frac;
                      }
                    },
                    child: SizedBox(
                      width: isCompactMobile ? 148 : 168,
                      height: isCompactMobile ? 148 : 168,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: Size.square(isCompactMobile ? 148 : 168),
                            painter: _ExpenseDonutChartPainter(
                              slices: slices,
                              total: totalExpense,
                              selectedCategory: _selectedExpenseCategory,
                              strokeWidth: isCompactMobile ? 20 : 24,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  selectedSlice != null
                                      ? selectedSlice.category.toUpperCase()
                                      : 'TOTAL EXPENSE',
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF64748B),
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '₹${_formatIndianCurrency(selectedSlice?.amount ?? totalExpense)}',
                                    style: GoogleFonts.inter(
                                      fontSize: isCompactMobile ? 15 : 17,
                                      fontWeight: FontWeight.w800,
                                      color: selectedSlice != null
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  selectedSlice != null
                                      ? '${selectedSlice.percentage.toStringAsFixed(1)}% Share'
                                      : '100% Volume',
                                  style: GoogleFonts.inter(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF16A34A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                ...slices.map((s) {
                  final isSelected = _selectedExpenseCategory == s.category;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: MouseRegion(
                      onEnter: (_) =>
                          setState(() => _selectedExpenseCategory = s.category),
                      onExit: (_) => setState(() {
                        if (_selectedExpenseCategory == s.category) {
                          _selectedExpenseCategory = null;
                        }
                      }),
                      child: InkWell(
                        onTap: () => _openExpenseVouchersModal(
                          initialCategory: s.category,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFFF0FDF4)
                                : const Color(0xFFFAFAFA),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF22C55E)
                                  : const Color(0xFFE2E8F0),
                              width: isSelected ? 1.4 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: s.color,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  s.category,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '₹${_formatIndianCurrency(s.amount)}',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    '${s.percentage.toStringAsFixed(1)}%',
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF16A34A),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                LucideIcons.arrowRight,
                                size: 12,
                                color: Color(0xFF64748B),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }

  Widget _buildTopPerformingProductsCard(
    BuildContext context,
    WidgetRef ref, [
    bool isCompactMobile = false,
  ]) {
    double toNum(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) {
        return double.tryParse(v.replaceAll(',', '').trim()) ?? 0.0;
      }
      return 0.0;
    }

    final displayProducts = _topProducts.take(5).toList();

    return BentoCard(
      title: 'Top Performing Products',
      subtitle: isCompactMobile
          ? null
          : 'Highest volume contributors matrix.',
      icon: LucideIcons.package,
      iconColor: const Color(0xFF2563EB),
      iconBackgroundColor: const Color(0xFFEFF6FF),
      padding: EdgeInsets.all(isCompactMobile ? 12 : 24),
      trailing: InkWell(
        onTap: _openProductPerformanceMatrixModal,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompactMobile ? 8 : 10,
            vertical: isCompactMobile ? 4 : 6,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'View Details (${_topProducts.length})',
                style: GoogleFonts.inter(
                  fontSize: isCompactMobile ? 10.5 : 11.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF166534),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                LucideIcons.externalLink,
                size: 12,
                color: Color(0xFF166534),
              ),
            ],
          ),
        ),
      ),
      child: displayProducts.isEmpty
          ? Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                vertical: isCompactMobile ? 18 : 36,
                horizontal: isCompactMobile ? 12 : 20,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Column(
                children: [
                  Container(
                    width: isCompactMobile ? 36 : 46,
                    height: isCompactMobile ? 36 : 46,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.boxes,
                      size: isCompactMobile ? 18 : 22,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  SizedBox(height: isCompactMobile ? 10 : 12),
                  Text(
                    'No Product Sales Analytics Logged Yet',
                    style: GoogleFonts.inter(
                      fontSize: isCompactMobile ? 12.5 : 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1F2937),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'As sales orders and invoice line items are fulfilled, top contributing items will appear here.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: isCompactMobile ? 11 : 12,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: displayProducts.asMap().entries.map((entry) {
                final rank = entry.key + 1;
                final p = entry.value;
                final name = (p['name'] ?? p['product_name'] ?? 'Product')
                    .toString()
                    .trim();
                final sku = (p['sku'] ?? 'N/A').toString().trim();
                final unit = (p['unit'] ?? 'pcs').toString().trim();
                final soldVal = toNum(p['sold'] ?? p['qty_sold']);
                final soldStr = soldVal == soldVal.roundToDouble()
                    ? soldVal.round().toString()
                    : soldVal.toStringAsFixed(1);
                final totalSales =
                    toNum(p['total_sales'] ?? p['revenue'] ?? p['amount']);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => _navigateToStockLogForProduct(p),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAFAFA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFBBF7D0)),
                            ),
                            child: Text(
                              '#$rank',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF166534),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Sold: $soldStr $unit  •  ${sku.isEmpty ? 'N/A' : sku}',
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: const Color(0xFF64748B),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '₹${_formatIndianCurrency(totalSales)}',
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'DETAILS →',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF16A34A),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
    );
  }

  static double _parseNum(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString().replaceAll(',', '').trim()) ?? 0.0;
  }

  String _periodBadgeLabel() {
    switch (_selectedTimeframe) {
      case 'today':
        return 'Today';
      case 'this_month':
        return 'This Month';
      case 'all_time':
        return 'All Time';
      case 'calendar':
        return 'Custom Range';
      case 'fy_2026_27':
      default:
        return 'FY 2026-27';
    }
  }

  void _navigateToStockLogForProduct(Map<String, dynamic> p) {
    final stocksState = ref.read(stocksStateProvider);
    final pid = (p['product_id'] ?? p['id'] ?? '').toString().trim();
    final sku = (p['sku'] ?? '').toString().trim();
    final name = (p['name'] ?? p['product_name'] ?? 'Product').toString().trim();
    final unit = (p['unit'] ?? 'PCS').toString().trim().toUpperCase();
    final category = (p['category'] ?? p['category_name'] ?? 'General')
        .toString()
        .trim();

    StockRecordModel? matched;
    for (final s in stocksState.stocks) {
      if (pid.isNotEmpty && s.productId == pid) {
        matched = s;
        break;
      }
      if (sku.isNotEmpty &&
          sku.toLowerCase() != 'n/a' &&
          s.sku.trim().toLowerCase() == sku.toLowerCase()) {
        matched = s;
        break;
      }
      if (name.isNotEmpty &&
          s.productName.trim().toLowerCase() == name.toLowerCase()) {
        matched = s;
        break;
      }
    }

    final qty = _parseNum(p['stock'] ?? p['stock_on_hand'] ?? p['quantity']).round();
    final soldVal = _parseNum(p['sold'] ?? p['qty_sold']);
    final revenue = _parseNum(p['total_sales'] ?? p['revenue'] ?? p['amount']);
    final avgRate = soldVal > 0 ? revenue / soldVal : _parseNum(p['rate'] ?? p['price']);

    final target = matched ??
        StockRecordModel(
          id: pid.isNotEmpty ? pid : name,
          productId: pid,
          productName: name,
          sku: sku == 'N/A' ? '' : sku,
          warehouseId: '',
          warehouseName: 'Main Godown',
          quantity: qty,
          availableStock: qty,
          unit: unit.isEmpty ? 'PCS' : unit,
          categoryName: category.isEmpty ? 'General' : category,
          sellingPrice: avgRate > 0 ? avgRate : null,
        );

    ref.read(pendingStockDetailTargetProvider.notifier).state = target;
    ref.read(navigationProvider.notifier).setRoute(AppRoute.stock);
  }

  void _openProductPerformanceMatrixModal() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _ProductPerformanceMatrixDialog(
        products: _topProducts,
        periodLabel: _periodBadgeLabel(),
        formatCurrency: _formatIndianCurrency,
        toNum: _parseNum,
        onOpenCatalog: () {
          Navigator.pop(ctx);
          ref.read(navigationProvider.notifier).setRoute(AppRoute.products);
        },
        onOpenStockLog: (productMap) {
          Navigator.pop(ctx);
          _navigateToStockLogForProduct(productMap);
        },
      ),
    );
  }

  void _openExpenseVouchersModal({String? initialCategory}) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _ExpenseVouchersDialog(
        expenses: _timeframeExpenses,
        initialCategory: initialCategory,
        periodLabel: _periodBadgeLabel(),
        formatCurrency: _formatIndianCurrency,
        onOpenExpensesPage: () {
          Navigator.pop(ctx);
          ref.read(navigationProvider.notifier).setRoute(AppRoute.expenses);
        },
      ),
    );
  }
}

class _ExpenseDonutSlice {
  final String category;
  final double amount;
  final double percentage;
  final Color color;

  const _ExpenseDonutSlice({
    required this.category,
    required this.amount,
    required this.percentage,
    required this.color,
  });
}

class _ExpenseDonutChartPainter extends CustomPainter {
  final List<_ExpenseDonutSlice> slices;
  final double total;
  final String? selectedCategory;
  final double strokeWidth;

  const _ExpenseDonutChartPainter({
    required this.slices,
    required this.total,
    required this.selectedCategory,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    if (total <= 0 || slices.isEmpty) {
      final bgPaint = Paint()
        ..color = const Color(0xFFE2E8F0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawCircle(center, radius, bgPaint);
      return;
    }

    double startAngle = -math.pi / 2;
    for (final slice in slices) {
      if (slice.amount <= 0) continue;
      final sweep = (slice.amount / total) * 2 * math.pi;
      final isSelected = selectedCategory == slice.category;
      final isDimmed =
          selectedCategory != null && selectedCategory != slice.category;

      final paint = Paint()
        ..color = isDimmed ? slice.color.withValues(alpha: 0.35) : slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? strokeWidth + 4 : strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _ExpenseDonutChartPainter oldDelegate) =>
      oldDelegate.total != total ||
      oldDelegate.selectedCategory != selectedCategory ||
      oldDelegate.slices.length != slices.length;
}

class _MobileQuickActionTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isCompact;
  final VoidCallback onTap;

  const _MobileQuickActionTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.isCompact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final iconBoxSize = isCompact ? 42.0 : 46.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        splashColor: color.withValues(alpha: 0.12),
        highlightColor: color.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: iconBoxSize,
                height: iconBoxSize,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: color.withValues(alpha: 0.18),
                    width: 1.0,
                  ),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: isCompact ? 19 : 21,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: isCompact ? 10.5 : 11,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: const Color(0xFF1F2937),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManageShortcutsDashedButton extends StatelessWidget {
  final VoidCallback onTap;

  const _ManageShortcutsDashedButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: const Color(0xFF86EFAC),
            borderRadius: 12,
            dashLength: 4.0,
            spaceLength: 3.5,
            strokeWidth: 1.2,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.plus,
                  color: Color(0xFF166534),
                  size: 14,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '+ Manage Shortcuts',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: const Color(0xFF166534),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashLength;
  final double spaceLength;
  final double borderRadius;

  _DashedBorderPainter({
    required this.color,
    this.strokeWidth = 1.0,
    this.dashLength = 4.0,
    this.spaceLength = 3.0,
    this.borderRadius = 12.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        strokeWidth / 2,
        strokeWidth / 2,
        size.width - strokeWidth,
        size.height - strokeWidth,
      ),
      Radius.circular(borderRadius),
    );

    final path = Path()..addRRect(rrect);
    final pathMetrics = path.computeMetrics();

    for (final metric in pathMetrics) {
      double distance = 0.0;
      while (distance < metric.length) {
        final start = distance;
        final end = distance + dashLength;
        final segment = metric.extractPath(
          start,
          end > metric.length ? metric.length : end,
        );
        canvas.drawPath(segment, paint);
        distance += dashLength + spaceLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      color != oldDelegate.color ||
      strokeWidth != oldDelegate.strokeWidth ||
      dashLength != oldDelegate.dashLength ||
      spaceLength != oldDelegate.spaceLength ||
      borderRadius != oldDelegate.borderRadius;
}

class _ProductPerformanceMatrixDialog extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>> products;
  final String periodLabel;
  final String Function(double) formatCurrency;
  final double Function(dynamic) toNum;
  final VoidCallback onOpenCatalog;
  final ValueChanged<Map<String, dynamic>> onOpenStockLog;

  const _ProductPerformanceMatrixDialog({
    required this.products,
    required this.periodLabel,
    required this.formatCurrency,
    required this.toNum,
    required this.onOpenCatalog,
    required this.onOpenStockLog,
  });

  @override
  ConsumerState<_ProductPerformanceMatrixDialog> createState() =>
      _ProductPerformanceMatrixDialogState();
}

class _ProductPerformanceMatrixDialogState
    extends ConsumerState<_ProductPerformanceMatrixDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _sortByRevenue = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final stocksState = ref.read(stocksStateProvider);
      if (stocksState.stocks.isEmpty && !stocksState.isLoadingStocks) {
        ref.read(stocksStateProvider.notifier).loadStocks();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  StockRecordModel? _findStockForProduct(
    Map<String, dynamic> p,
    StocksState stocksState,
  ) {
    final pid = (p['product_id'] ?? p['id'] ?? '').toString().trim();
    final sku = (p['sku'] ?? '').toString().trim();
    final name = (p['name'] ?? p['product_name'] ?? '').toString().trim();

    for (final s in stocksState.stocks) {
      if (pid.isNotEmpty && s.productId == pid) return s;
      if (sku.isNotEmpty &&
          sku.toLowerCase() != 'n/a' &&
          s.sku.trim().toLowerCase() == sku.toLowerCase()) {
        return s;
      }
      if (name.isNotEmpty &&
          s.productName.trim().toLowerCase() == name.toLowerCase()) {
        return s;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final stocksState = ref.watch(stocksStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isMobile = screenWidth < 760;

    final query = _searchCtrl.text.trim().toLowerCase();
    final enriched = widget.products.map((p) {
      final stockMatch = _findStockForProduct(p, stocksState);
      final name =
          (p['name'] ?? p['product_name'] ?? 'Product').toString().trim();
      final sku = (p['sku'] ?? stockMatch?.sku ?? 'N/A').toString().trim();
      final category = (p['category'] ??
              p['category_name'] ??
              stockMatch?.categoryName ??
              'General')
          .toString()
          .trim();
      final unit = (p['unit'] ?? stockMatch?.unit ?? 'PCS')
          .toString()
          .trim()
          .toUpperCase();
      final sold = widget.toNum(p['sold'] ?? p['qty_sold']);
      final revenue =
          widget.toNum(p['total_sales'] ?? p['revenue'] ?? p['amount']);
      final avgRate = sold > 0
          ? revenue / sold
          : widget.toNum(p['rate'] ?? p['price'] ?? stockMatch?.sellingPrice);
      final bills = widget.toNum(
        p['bills'] ?? p['bill_count'] ?? p['invoice_count'] ?? p['orders'],
      ).round();
      final stockQty = stockMatch != null
          ? stockMatch.effectiveAvailableStock
          : widget
              .toNum(p['stock'] ?? p['stock_on_hand'] ?? p['quantity'])
              .round();

      return (
        raw: p,
        name: name,
        sku: sku.isEmpty ? 'N/A' : sku,
        category: category.isEmpty ? 'General' : category,
        unit: unit.isEmpty ? 'PCS' : unit,
        sold: sold,
        revenue: revenue,
        avgRate: avgRate,
        bills: bills,
        stockQty: stockQty,
      );
    }).where((item) {
      if (query.isEmpty) return true;
      return item.name.toLowerCase().contains(query) ||
          item.sku.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query);
    }).toList();

    enriched.sort((a, b) {
      if (_sortByRevenue) {
        return b.revenue.compareTo(a.revenue);
      }
      return b.sold.compareTo(a.sold);
    });

    final maxSold = enriched.fold<double>(
      0.0,
      (m, e) => e.sold > m ? e.sold : m,
    );
    final totalRevenue = enriched.fold<double>(
      0.0,
      (sum, e) => sum + e.revenue,
    );

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 28,
        vertical: isMobile ? 16 : 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isMobile ? 18 : 22),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 1020,
          maxHeight: screenHeight * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 14 : 24,
                isMobile ? 14 : 20,
                isMobile ? 14 : 20,
                14,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: isMobile ? 38 : 44,
                    height: isMobile ? 38 : 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: const Icon(
                      LucideIcons.box,
                      color: Color(0xFF15803D),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Product Sales Performance Matrix',
                              style: GoogleFonts.inter(
                                fontSize: isMobile ? 15.5 : 18.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                                letterSpacing: -0.3,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                widget.periodLabel,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0369A1),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Full ranked analytics of revenue contribution, sold units, and live inventory levels.',
                          style: GoogleFonts.inter(
                            fontSize: isMobile ? 11.5 : 12.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Icon(
                        LucideIcons.x,
                        size: 16,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),

            // Search & Sort Controls
            Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 14 : 24,
                14,
                isMobile ? 14 : 24,
                10,
              ),
              child: isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSearchBox(),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: _buildSortAndCatalogRow(),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: _buildSearchBox()),
                        const SizedBox(width: 12),
                        _buildSortAndCatalogRow(),
                      ],
                    ),
            ),

            // Body
            Flexible(
              child: enriched.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 42,
                        horizontal: 24,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.packageSearch,
                            size: 36,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No matching products found',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Try clearing the search box or switching the dashboard period.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    )
                  : isMobile
                      ? ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
                          shrinkWrap: true,
                          physics: const BouncingScrollPhysics(),
                          itemCount: enriched.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, idx) {
                            final item = enriched[idx];
                            final rank = idx + 1;
                            final soldStr = item.sold == item.sold.roundToDouble()
                                ? item.sold.round().toString()
                                : item.sold.toStringAsFixed(1);
                            final isOut = item.stockQty <= 0;
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      _rankBadge(rank),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: const Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  'SKU: ${item.sku}',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 11,
                                                    color: const Color(
                                                      0xFF64748B,
                                                    ),
                                                  ),
                                                ),
                                                if (item.bills > 0)
                                                  _billsBadge(item.bills),
                                                _categoryPill(item.category),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _mobileMetric(
                                          'UNITS SOLD',
                                          '$soldStr ${item.unit}',
                                        ),
                                      ),
                                      Expanded(
                                        child: _mobileMetric(
                                          'TOTAL REVENUE',
                                          '₹${widget.formatCurrency(item.revenue)}',
                                          valueColor: const Color(0xFF15803D),
                                        ),
                                      ),
                                      Expanded(
                                        child: _mobileMetric(
                                          'AVG RATE',
                                          '₹${widget.formatCurrency(item.avgRate)}',
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _stockPill(
                                        item.stockQty,
                                        item.unit,
                                        isOut,
                                      ),
                                      _stockLogButton(
                                        () => widget.onOpenStockLog(item.raw),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(24, 6, 24, 16),
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            children: [
                              // Table Header
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: const [
                                    SizedBox(
                                      width: 52,
                                      child: _MatrixHeaderText('RANK'),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: _MatrixHeaderText(
                                        'PRODUCT & DETAILS',
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: _MatrixHeaderText('CATEGORY'),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: _MatrixHeaderText('UNITS SOLD'),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: _MatrixHeaderText(
                                        'TOTAL REVENUE',
                                        alignRight: true,
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: _MatrixHeaderText(
                                        'AVG RATE',
                                        alignRight: true,
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: _MatrixHeaderText(
                                        'STOCK ON HAND',
                                        alignCenter: true,
                                      ),
                                    ),
                                    SizedBox(
                                      width: 112,
                                      child: _MatrixHeaderText(
                                        'ACTION',
                                        alignRight: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              ...enriched.asMap().entries.map((entry) {
                                final rank = entry.key + 1;
                                final item = entry.value;
                                final soldStr =
                                    item.sold == item.sold.roundToDouble()
                                        ? item.sold.round().toString()
                                        : item.sold.toStringAsFixed(1);
                                final progress = maxSold > 0
                                    ? (item.sold / maxSold).clamp(0.0, 1.0)
                                    : 0.0;
                                final isOut = item.stockQty <= 0;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 52,
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: _rankBadge(rank),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: const Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  'SKU:  ${item.sku}',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 11,
                                                    color: const Color(
                                                      0xFF64748B,
                                                    ),
                                                  ),
                                                ),
                                                if (item.bills > 0)
                                                  _billsBadge(item.bills),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: _categoryPill(item.category),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Text(
                                              '$soldStr ${item.unit}',
                                              style: GoogleFonts.inter(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            SizedBox(
                                              width: 68,
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                child: LinearProgressIndicator(
                                                  value: progress,
                                                  minHeight: 4,
                                                  backgroundColor:
                                                      const Color(0xFFE2E8F0),
                                                  valueColor:
                                                      const AlwaysStoppedAnimation<
                                                        Color
                                                      >(Color(0xFF16A34A)),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          '₹${widget.formatCurrency(item.revenue)}',
                                          textAlign: TextAlign.right,
                                          style: GoogleFonts.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: const Color(0xFF15803D),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          '₹${widget.formatCurrency(item.avgRate)}',
                                          textAlign: TextAlign.right,
                                          style: GoogleFonts.inter(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF334155),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Center(
                                          child: _stockPill(
                                            item.stockQty,
                                            item.unit,
                                            isOut,
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 112,
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: _stockLogButton(
                                            () =>
                                                widget.onOpenStockLog(item.raw),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
            ),

            // Footer
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 14 : 24,
                vertical: 12,
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text(
                    'Showing ${enriched.length} of ${widget.products.length} ranked products',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    'Total Revenue: ₹${widget.formatCurrency(totalRevenue)}',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: const Color(0xFF15803D),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBox() {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (_) => setState(() {}),
        style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF0F172A)),
        decoration: InputDecoration(
          hintText: 'Search by product name, SKU code, or category...',
          hintStyle: GoogleFonts.inter(
            fontSize: 12.5,
            color: const Color(0xFF94A3B8),
          ),
          prefixIcon: const Icon(
            LucideIcons.search,
            size: 16,
            color: Color(0xFF94A3B8),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }

  Widget _buildSortAndCatalogRow() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Sort:',
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(width: 8),
        _sortChip(
          label: 'Revenue (High → Low)',
          active: _sortByRevenue,
          onTap: () => setState(() => _sortByRevenue = true),
        ),
        const SizedBox(width: 6),
        _sortChip(
          label: 'Sold Volume (Units)',
          active: !_sortByRevenue,
          onTap: () => setState(() => _sortByRevenue = false),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: widget.onOpenCatalog,
          icon: const Icon(LucideIcons.externalLink, size: 13),
          label: Text(
            'Catalog',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF334155),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sortChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFECFDF5) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? const Color(0xFF15803D) : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  Widget _rankBadge(int rank) {
    final isTop = rank == 1;
    return Container(
      width: 34,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isTop ? const Color(0xFFECFDF5) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '#$rank',
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: isTop ? const Color(0xFF15803D) : const Color(0xFF475569),
        ),
      ),
    );
  }

  Widget _billsBadge(int bills) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFDCFCE7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$bills ${bills == 1 ? 'bill' : 'bills'}',
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF15803D),
        ),
      ),
    );
  }

  Widget _categoryPill(String category) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF3E8FF),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        category,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF7C3AED),
        ),
      ),
    );
  }

  Widget _stockPill(int qty, String unit, bool isOut) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: isOut ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isOut ? const Color(0xFFFECACA) : const Color(0xFFA7F3D0),
        ),
      ),
      child: Text(
        '$qty $unit',
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: isOut ? const Color(0xFFDC2626) : const Color(0xFF15803D),
        ),
      ),
    );
  }

  Widget _stockLogButton(VoidCallback onTap) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: const Icon(LucideIcons.externalLink, size: 12, color: Colors.white),
      label: Text(
        'Stock Log',
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF1E5631),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  Widget _mobileMetric(String label, String value, {Color? valueColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF94A3B8),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: valueColor ?? const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}

class _MatrixHeaderText extends StatelessWidget {
  final String text;
  final bool alignRight;
  final bool alignCenter;

  const _MatrixHeaderText(
    this.text, {
    this.alignRight = false,
    this.alignCenter = false,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: alignRight
          ? TextAlign.right
          : (alignCenter ? TextAlign.center : TextAlign.left),
      style: GoogleFonts.inter(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF64748B),
        letterSpacing: 0.4,
      ),
    );
  }
}

class _ExpenseVouchersDialog extends StatefulWidget {
  final List<ExpenseApiRecord> expenses;
  final String? initialCategory;
  final String periodLabel;
  final String Function(double) formatCurrency;
  final VoidCallback onOpenExpensesPage;

  const _ExpenseVouchersDialog({
    required this.expenses,
    this.initialCategory,
    required this.periodLabel,
    required this.formatCurrency,
    required this.onOpenExpensesPage,
  });

  @override
  State<_ExpenseVouchersDialog> createState() => _ExpenseVouchersDialogState();
}

class _ExpenseVouchersDialogState extends State<_ExpenseVouchersDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  String? _selectedCategory;

  static const _palette = [
    Color(0xFF166534),
    Color(0xFF16A34A),
    Color(0xFF22C55E),
    Color(0xFF4ADE80),
    Color(0xFF86EFAC),
    Color(0xFF0D9488),
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _categoryOf(ExpenseApiRecord e) =>
      e.category.trim().isEmpty ? 'Uncategorized' : e.category.trim();

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isMobile = screenWidth < 720;
    final q = _searchCtrl.text.trim().toLowerCase();

    final categoryTotals = <String, double>{};
    for (final e in widget.expenses) {
      final cat = _categoryOf(e);
      categoryTotals[cat] =
          (categoryTotals[cat] ?? 0.0) + (e.totalPaid < 0 ? 0.0 : e.totalPaid);
    }
    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final filtered = widget.expenses.where((e) {
      if (_selectedCategory != null && _categoryOf(e) != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return _categoryOf(e).toLowerCase().contains(q) ||
          e.title.toLowerCase().contains(q) ||
          e.description.toLowerCase().contains(q) ||
          e.payee.toLowerCase().contains(q) ||
          e.paymentMode.toLowerCase().contains(q) ||
          e.voucherNo.toLowerCase().contains(q);
    }).toList();

    final total = filtered.fold<double>(0.0, (sum, e) => sum + e.totalPaid);

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 28,
        vertical: isMobile ? 16 : 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isMobile ? 18 : 22),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 960,
          maxHeight: screenHeight * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 14 : 24,
                isMobile ? 14 : 20,
                isMobile ? 14 : 20,
                14,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: isMobile ? 38 : 44,
                    height: isMobile ? 38 : 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Icon(
                      LucideIcons.receipt,
                      color: Color(0xFFD97706),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Expense Distribution & Voucher Ledger',
                              style: GoogleFonts.inter(
                                fontSize: isMobile ? 15 : 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                widget.periodLabel,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFB45309),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Inspect individual vouchers, payee details, and categorized expenditure.',
                          style: GoogleFonts.inter(
                            fontSize: isMobile ? 11.5 : 12.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Icon(
                        LucideIcons.x,
                        size: 16,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),

            // Category Filter Pills
            if (sortedCategories.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 14 : 24,
                  12,
                  isMobile ? 14 : 24,
                  0,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildCategoryPill(
                        label: 'All Categories (${widget.expenses.length})',
                        selected: _selectedCategory == null,
                        onTap: () => setState(() => _selectedCategory = null),
                      ),
                      ...sortedCategories.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final cat = entry.value.key;
                        final amt = entry.value.value;
                        final isSel = _selectedCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: _buildCategoryPill(
                            label: '$cat (₹${widget.formatCurrency(amt)})',
                            dotColor: _palette[idx % _palette.length],
                            selected: isSel,
                            isGreenSelected: true,
                            onTap: () => setState(
                              () => _selectedCategory = isSel ? null : cat,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),

            // Search & Full Expense Manager Link
            Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 14 : 24,
                12,
                isMobile ? 14 : 24,
                10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: const Color(0xFF0F172A),
                        ),
                        decoration: InputDecoration(
                          hintText:
                              'Search by voucher #, payee name, notes, or payment mode...',
                          hintStyle: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: const Color(0xFF94A3B8),
                          ),
                          prefixIcon: const Icon(
                            LucideIcons.search,
                            size: 16,
                            color: Color(0xFF94A3B8),
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: widget.onOpenExpensesPage,
                    icon: const Icon(LucideIcons.externalLink, size: 13),
                    label: Text(
                      isMobile ? 'Expense Manager' : 'Open Full Expense Manager',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB45309),
                      backgroundColor: const Color(0xFFFFFBEB),
                      side: const BorderSide(color: Color(0xFFFCD34D)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Table / Mobile List
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 42,
                        horizontal: 24,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.receiptText,
                            size: 36,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No expense vouchers found',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Record business expenses or adjust filters to inspect voucher details.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    )
                  : isMobile
                      ? ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
                          shrinkWrap: true,
                          physics: const BouncingScrollPhysics(),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final exp = filtered[idx];
                            final cat = _categoryOf(exp);
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                exp.voucherNo.isNotEmpty
                                                    ? exp.voucherNo
                                                    : 'EXP-${exp.id}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.inter(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      const Color(0xFF0F172A),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFEF3C7),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                cat,
                                                style: GoogleFonts.inter(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      const Color(0xFFB45309),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          [
                                            if (exp.date.isNotEmpty) exp.date,
                                            if (exp.payee.isNotEmpty) exp.payee,
                                            if (exp.paymentMode.isNotEmpty)
                                              exp.paymentMode,
                                          ].join('  •  '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 11.5,
                                            color: const Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    '₹${widget.formatCurrency(exp.totalPaid)}',
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    _colHeader('VOUCHER #', flex: 18),
                                    _colHeader('DATE', flex: 12),
                                    _colHeader('CATEGORY', flex: 14),
                                    _colHeader('PAYEE / VENDOR', flex: 16),
                                    _colHeader('PAYMENT MODE', flex: 12),
                                    _colHeader(
                                      'AMOUNT',
                                      flex: 14,
                                      alignRight: true,
                                    ),
                                    _colHeader('DESCRIPTION / PURPOSE', flex: 14),
                                  ],
                                ),
                              ),
                              ...filtered.map((exp) {
                                final cat = _categoryOf(exp);
                                final desc = exp.description.trim().isNotEmpty
                                    ? exp.description.trim()
                                    : (exp.title.trim().isNotEmpty
                                        ? exp.title.trim()
                                        : '-');
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFAFAFA),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFF1F5F9),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 18,
                                        child: Text(
                                          exp.voucherNo.isNotEmpty
                                              ? exp.voucherNo
                                              : 'EXP-${exp.id}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 12,
                                        child: Text(
                                          exp.date.isNotEmpty ? exp.date : '-',
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            color: const Color(0xFF64748B),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 14,
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEF3C7),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              cat,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: const Color(0xFFB45309),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 16,
                                        child: Text(
                                          exp.payee.isNotEmpty
                                              ? exp.payee
                                              : '-',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 12,
                                        child: Text(
                                          exp.paymentMode.isNotEmpty
                                              ? exp.paymentMode
                                              : '-',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            color: const Color(0xFF334155),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 14,
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            '₹${widget.formatCurrency(exp.totalPaid)}',
                                            style: GoogleFonts.inter(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFFDC2626),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        flex: 14,
                                        child: Text(
                                          desc,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            color: const Color(0xFF64748B),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
            ),

            // Footer
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 14 : 24,
                vertical: 12,
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text(
                    'Showing ${filtered.length} of ${widget.expenses.length} expense vouchers',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    'Filtered Outflow Total: ₹${widget.formatCurrency(total)}',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: const Color(0xFFDC2626),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _colHeader(String text, {required int flex, bool alignRight = false}) {
    return Expanded(
      flex: flex,
      child: Align(
        alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
        child: Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF64748B),
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryPill({
    required String label,
    Color? dotColor,
    required bool selected,
    bool isGreenSelected = false,
    required VoidCallback onTap,
  }) {
    final bg = selected
        ? (isGreenSelected ? const Color(0xFFECFDF5) : const Color(0xFFFEF3C7))
        : Colors.white;
    final border = selected
        ? (isGreenSelected ? const Color(0xFF16A34A) : const Color(0xFFD97706))
        : const Color(0xFFE2E8F0);
    final fg = selected
        ? (isGreenSelected ? const Color(0xFF166534) : const Color(0xFFB45309))
        : const Color(0xFF334155);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border, width: selected ? 1.3 : 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

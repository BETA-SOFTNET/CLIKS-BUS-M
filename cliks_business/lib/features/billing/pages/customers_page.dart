import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../widgets/app_ui_kit.dart';
import '../customers/models/customer_models.dart';
import '../customers/providers/customers_state_provider.dart';
import '../customers/widgets/customer_ledger_dialog.dart';
import '../customers/widgets/customer_monthly_bill_dialog.dart';
import '../customers/widgets/customer_record_payment_dialog.dart';
import '../widgets/customer_registration_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pagination_footer.dart';

class CustomersPage extends ConsumerStatefulWidget {
  const CustomersPage({super.key});

  @override
  ConsumerState<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends ConsumerState<CustomersPage> {
  int _activeTab = 0; // 0: Customers List, 1: Aging & Collection Reports
  int _customersPage = 0;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════════════
  // MODALS & ACTIONS
  // ═══════════════════════════════════════════════════════════════════
  void _openAddCustomerModal() {
    final notifier = ref.read(customersStateProvider.notifier);
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return CustomerRegistrationDialog(
          onClose: () => Navigator.pop(ctx),
          onSubmitAsync: (formData) async {
            await notifier.createCustomer(formData.toApiPayload());
            if (mounted) {
              AppSnackbar.show(
                context,
                'Customer "${formData.name.trim()}" registered successfully!',
                type: SnackType.success,
              );
            }
          },
        );
      },
    );
  }

  void _openEditCustomerModal(CustomerModel customer) {
    final notifier = ref.read(customersStateProvider.notifier);
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return CustomerRegistrationDialog(
          initialCustomer: customer,
          onClose: () => Navigator.pop(ctx),
          onSubmitAsync: (formData) async {
            await notifier.updateCustomer(customer.id, formData.toApiPayload());
            if (mounted) {
              AppSnackbar.show(
                context,
                'Customer "${formData.name.trim()}" updated.',
                type: SnackType.success,
              );
            }
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteCustomer(CustomerModel customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Customer',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Are you sure you want to delete "${customer.name}"? This action cannot be undone.',
          style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(customersStateProvider.notifier)
          .deleteCustomer(customer.id);
      if (mounted) {
        AppSnackbar.show(
          context,
          'Deleted customer "${customer.name}".',
          type: SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error,
        );
      }
    }
  }

  Future<void> _exportCustomersCsv(CustomersState state) async {
    final list = state.customers;
    if (list.isEmpty) {
      AppSnackbar.show(
        context,
        'No customers available to export.',
        type: SnackType.warning,
      );
      return;
    }
    final csv = buildCustomersCsv(list);
    await Clipboard.setData(ClipboardData(text: csv));
    if (mounted) {
      AppSnackbar.show(
        context,
        'Exported ${list.length} customer(s) CSV to clipboard.',
        type: SnackType.success,
      );
    }
  }

  void _openLedgerModal(CustomerModel customer) {
    showDialog(
      context: context,
      builder: (ctx) => CustomerLedgerDialog(
        customer: customer,
        onOpenMonthlyBill: () => _openMonthlyBillModal(customer),
        onOpenRecordPayment: () => _openRecordPaymentModal(customer),
      ),
    );
  }

  void _openMonthlyBillModal(CustomerModel customer) {
    showDialog(
      context: context,
      builder: (ctx) => CustomerMonthlyBillDialog(customer: customer),
    );
  }

  void _openRecordPaymentModal(CustomerModel customer) {
    showDialog(
      context: context,
      builder: (ctx) => CustomerRecordPaymentDialog(customer: customer),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // MAIN BUILD
  // ═══════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(customersStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 950;
    final isDesktop = !isMobile ||
        screenWidth >= 950 ||
        AppColors.isDesktopPlatform(context);

    if (isDesktop) {
      return _buildDesktopView(state, isMobile);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      floatingActionButton: (isMobile && _activeTab == 0)
          ? Padding(
              padding: const EdgeInsets.only(bottom: 76),
              child: FloatingActionButton.extended(
                onPressed: _openAddCustomerModal,
                backgroundColor: const Color(0xFF166534),
                elevation: 4,
                icon: const Icon(LucideIcons.plus, color: Colors.white, size: 18),
                label: const Text(
                  'Add Customer',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          : null,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _buildHeroSummary(state, isMobile)
                .animate()
                .fadeIn(duration: 400.ms)
                .slideY(begin: -0.05, end: 0),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 6)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyTabNavDelegate(
              height: isMobile ? 50 : 56,
              child: Container(
                color: const Color(0xFFF8F9FB),
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: _buildTabNav(state, isMobile),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 8)),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 24,
              0,
              isMobile ? 14 : 24,
              isMobile ? 140 : 40,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_activeTab == 0) ...[
                    _buildSearchFilterRow(state, isMobile),
                    const SizedBox(height: 16),
                    _buildCustomersContent(state, isMobile),
                  ] else if (_activeTab == 1) ...[
                    _buildAgingReportsView(state, isMobile),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MACOS / DESKTOP VIEW
  // ═══════════════════════════════════════════════════════════════
  Widget _buildDesktopView(CustomersState state, bool isMobile) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          isMobile ? 14 : 24,
          isMobile ? 14 : 20,
          isMobile ? 14 : 24,
          isMobile ? 100 : 40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(state, isMobile),
            const SizedBox(height: 20),
            _buildBentoMetrics(state, isMobile),
            const SizedBox(height: 20),
            _buildTabsBar(state, isMobile),
            const SizedBox(height: 18),
            if (_activeTab == 0) ...[
              _buildSearchFilterRow(state, isMobile),
              const SizedBox(height: 16),
              _buildCustomersContent(state, isMobile),
            ] else if (_activeTab == 1) ...[
              _buildAgingReportsView(state, isMobile),
            ],
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MOBILE HERO SUMMARY CARD
  // ═══════════════════════════════════════════════════════════════
  Widget _buildHeroSummary(CustomersState state, bool isMobile) {
    final aging = state.computeAgingReport();
    final efficiencyText =
        '${aging.collectionEfficiencyPct.toStringAsFixed(0)}%';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.heroGradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppColors.heroShadowColor,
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
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        LucideIcons.users,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'CUSTOMERS & UDHAAR LEDGER',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.activity,
                          size: 11,
                          color: Colors.greenAccent.shade100,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'LIVE LEDGER',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.greenAccent.shade100,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () =>
                        ref.read(customersStateProvider.notifier).refreshAll(),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        LucideIcons.refreshCw,
                        size: 13,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _exportCustomersCsv(state),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        LucideIcons.download,
                        size: 13,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildHeroChip(
                  'Active',
                  '${state.activeCustomersCount}',
                  isMobile,
                ),
                const SizedBox(width: 6),
                _buildHeroChip(
                  'Receivables',
                  formatInr(state.totalOutstanding),
                  isMobile,
                ),
                const SizedBox(width: 6),
                _buildHeroChip(
                  'Advance',
                  formatInr(state.totalAdvance),
                  isMobile,
                ),
                const SizedBox(width: 6),
                _buildHeroChip('Recovery', efficiencyText, isMobile),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroChip(String label, String value, bool isMobile) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.75),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildTabNav(CustomersState state, bool isMobile) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildPillTab(
              index: 0,
              label: 'Customers List',
              badgeCount: state.customers.length,
              icon: LucideIcons.users,
              isMobile: isMobile,
            ),
            const SizedBox(width: 8),
            _buildPillTab(
              index: 1,
              label: 'Aging & Collection Reports',
              icon: LucideIcons.trendingUp,
              isMobile: isMobile,
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // DESKTOP HEADER
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildHeader(CustomersState state, bool isMobile) {
    final titleBlock = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD1FAE5)),
          ),
          child: const Icon(
            LucideIcons.users,
            color: Color(0xFF16A34A),
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'Customers & Udhaar Ledger',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    final actionButtons = Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: state.isLoadingCustomers
              ? null
              : () => ref.read(customersStateProvider.notifier).refreshAll(),
          icon: const Icon(
            LucideIcons.refreshCw,
            size: 14,
            color: Color(0xFF334155),
          ),
          label: const Text(
            'Refresh',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF334155),
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 0,
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _exportCustomersCsv(state),
          icon: const Icon(
            LucideIcons.download,
            size: 14,
            color: Color(0xFF334155),
          ),
          label: const Text(
            'Download Customers (CSV)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF334155),
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 0,
          ),
        ),
        ElevatedButton.icon(
          onPressed: _openAddCustomerModal,
          icon: const Icon(LucideIcons.plus, size: 15, color: Colors.white),
          label: const Text(
            'Add Customer',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF166534),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 0,
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (isMobile || constraints.maxWidth < 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleBlock,
              const SizedBox(height: 14),
              actionButtons,
            ],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: titleBlock),
            const SizedBox(width: 16),
            Flexible(child: actionButtons),
          ],
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // 4-COLUMN BENTO KPI CARDS
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildBentoMetrics(CustomersState state, bool isMobile) {
    final aging = state.computeAgingReport();

    final card1 = _buildSingleMetricCard(
      label: 'ACTIVE CUSTOMERS',
      value: '${state.activeCustomersCount}',
      icon: LucideIcons.user,
      iconColor: const Color(0xFF9333EA),
      iconBg: const Color(0xFFF3E8FF),
    );

    final card2 = _buildSingleMetricCard(
      label: 'TOTAL OUTSTANDING (RECEIVABLES)',
      value: formatInr(state.totalOutstanding),
      icon: LucideIcons.alertCircle,
      iconColor: const Color(0xFFEF4444),
      iconBg: const Color(0xFFFEE2E2),
    );

    final card3 = _buildSingleMetricCard(
      label: 'ADVANCE RECEIVED',
      value: formatInr(state.totalAdvance),
      icon: LucideIcons.clock,
      iconColor: const Color(0xFF3B82F6),
      iconBg: const Color(0xFFDBEAFE),
    );

    final card4 = _buildSingleMetricCard(
      label: 'COLLECTION EFFICIENCY',
      value: '${aging.collectionEfficiencyPct.toStringAsFixed(0)}%',
      icon: LucideIcons.percent,
      iconColor: const Color(0xFF14B8A6),
      iconBg: const Color(0xFFCCFBF1),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 900 ? 4 : (w >= 460 ? 2 : 1);
        const spacing = 12.0;
        final cardW = (w - spacing * (cols - 1)) / cols;
        final cards = [card1, card2, card3, card4];
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards.map((c) => SizedBox(width: cardW, child: c)).toList(),
        );
      },
    );
  }

  Widget _buildSingleMetricCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x04000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.4,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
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
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: iconColor, size: 17),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // TABS BAR
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildTabsBar(CustomersState state, bool isMobile) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildPillTab(
            index: 0,
            label: 'Customers List',
            badgeCount: state.customers.length,
            icon: LucideIcons.users,
            isMobile: isMobile,
          ),
          const SizedBox(width: 10),
          _buildPillTab(
            index: 1,
            label: 'Aging & Collection Reports',
            icon: LucideIcons.trendingUp,
            isMobile: isMobile,
          ),
        ],
      ),
    );
  }

  Widget _buildPillTab({
    required int index,
    required String label,
    required IconData icon,
    int? badgeCount,
    bool isMobile = false,
  }) {
    final active = _activeTab == index;
    return GestureDetector(
      onTap: () => setState(() => _activeTab = index),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 12 : 16,
          vertical: isMobile ? 7 : 9,
        ),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF1E8E54) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? const Color(0xFF1E8E54) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: isMobile ? 13 : 15,
              color: active ? Colors.white : const Color(0xFF475569),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: isMobile ? 11.5 : 12.5,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : const Color(0xFF334155),
              ),
            ),
            if (badgeCount != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: active
                      ? Colors.white.withValues(alpha: 0.22)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badgeCount',
                  style: TextStyle(
                    fontSize: isMobile ? 10 : 10.5,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // SEARCH & FILTER ROW
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildSearchFilterRow(CustomersState state, bool isMobile) {
    final notifier = ref.read(customersStateProvider.notifier);

    final searchBox = Container(
      height: isMobile ? 36 : 42,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: notifier.setSearchQuery,
        style: TextStyle(
          fontSize: isMobile ? 12 : 13,
          color: const Color(0xFF0F172A),
        ),
        decoration: InputDecoration(
          hintText: 'Search by name, business or phone...',
          hintStyle: TextStyle(
            fontSize: isMobile ? 11.5 : 12.5,
            color: const Color(0xFF94A3B8),
          ),
          prefixIcon: Icon(
            LucideIcons.search,
            size: isMobile ? 14 : 16,
            color: const Color(0xFF94A3B8),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.symmetric(
            horizontal: isMobile ? 10 : 12,
            vertical: isMobile ? 8 : 11,
          ),
        ),
      ),
    );

    final typeItems = state.availableTypes;
    final currentType = typeItems.contains(state.selectedTypeFilter)
        ? state.selectedTypeFilter
        : 'All Types';

    final typeDropdown = Container(
      height: isMobile ? 36 : 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: currentType,
          isExpanded: isMobile,
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 13,
            color: Color(0xFF64748B),
          ),
          style: TextStyle(
            fontSize: isMobile ? 11.5 : 12.5,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF334155),
          ),
          items: typeItems
              .map(
                (t) => DropdownMenuItem(
                  value: t,
                  child: Text(t, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) notifier.setTypeFilter(val);
          },
        ),
      ),
    );

    const balanceOptions = [
      'All Balances',
      'Receivables Only',
      'Advance',
      'Settled (₹0)',
      'High Credit Limit',
    ];
    final currentBalance = balanceOptions.contains(state.selectedBalanceFilter)
        ? state.selectedBalanceFilter
        : 'All Balances';

    final balanceDropdown = Container(
      height: isMobile ? 36 : 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: currentBalance,
          isExpanded: isMobile,
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 13,
            color: Color(0xFF64748B),
          ),
          style: TextStyle(
            fontSize: isMobile ? 11.5 : 12.5,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF334155),
          ),
          items: balanceOptions
              .map(
                (b) => DropdownMenuItem(
                  value: b,
                  child: Text(b, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) notifier.setBalanceFilter(val);
          },
        ),
      ),
    );

    if (isMobile) {
      return Column(
        children: [
          searchBox,
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: typeDropdown),
              const SizedBox(width: 8),
              Expanded(child: balanceDropdown),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchBox),
        const SizedBox(width: 10),
        typeDropdown,
        const SizedBox(width: 10),
        balanceDropdown,
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // CUSTOMERS CONTENT (LOADING / ERROR / EMPTY / TABLE OR CARDS)
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildCustomersContent(CustomersState state, bool isMobile) {
    if (state.isLoadingCustomers && state.customers.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 56),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (state.customersError != null && state.customers.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Column(
          children: [
            const Icon(
              LucideIcons.alertCircle,
              size: 28,
              color: Color(0xFFDC2626),
            ),
            const SizedBox(height: 10),
            Text(
              state.customersError!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF991B1B)),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () =>
                  ref.read(customersStateProvider.notifier).loadCustomers(),
              icon: const Icon(LucideIcons.refreshCw, size: 14),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final filtered = state.filteredCustomers;
    final paged = paginateItems(filtered, _customersPage);

    if (isMobile) {
      return Column(
        children: [
          _buildMobileCustomersCardList(paged, state),
          if (filtered.isNotEmpty)
            PaginationFooter(
              totalItems: filtered.length,
              currentPage: _customersPage,
              itemLabel: 'customers',
              onPageChanged: (p) => setState(() => _customersPage = p),
            ),
        ],
      );
    }

    return Column(
      children: [
        _buildCustomersTable(paged, state),
        if (filtered.isNotEmpty)
          PaginationFooter(
            totalItems: filtered.length,
            currentPage: _customersPage,
            itemLabel: 'customers',
            onPageChanged: (p) => setState(() => _customersPage = p),
          ),
      ],
    );
  }

  Widget _buildCustomersTable(
    List<CustomerModel> filtered,
    CustomersState state,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x04000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = math.max(constraints.maxWidth, 1340.0);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: tableWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 26,
                          child: _buildTableHeaderCell('CUSTOMER NAME'),
                        ),
                        Expanded(
                          flex: 24,
                          child: _buildTableHeaderCell('BUSINESS / EMAIL'),
                        ),
                        Expanded(
                          flex: 16,
                          child: _buildTableHeaderCell('GSTIN / TYPE'),
                        ),
                        Expanded(
                          flex: 12,
                          child: _buildTableHeaderCell(
                            'CREDIT LIMIT',
                            alignment: Alignment.centerRight,
                          ),
                        ),
                        Expanded(
                          flex: 12,
                          child: _buildTableHeaderCell(
                            'OUTSTANDING',
                            alignment: Alignment.centerRight,
                          ),
                        ),
                        Expanded(
                          flex: 10,
                          child: _buildTableHeaderCell(
                            'LOYALTY POINTS',
                            alignment: Alignment.centerRight,
                          ),
                        ),
                        Expanded(
                          flex: 28,
                          child: _buildTableHeaderCell(
                            'ACTIONS',
                            alignment: Alignment.centerRight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (filtered.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Text(
                          'No customers matching your criteria.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ),
                    )
                  else
                    ...filtered.map((cust) {
                      final isBusy = state.busyCustomerIds.contains(cust.id);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFF1F5F9)),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 26,
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: cust.avatarBg,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Center(
                                      child: Text(
                                        cust.avatarLetter,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: cust.avatarFg,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cust.name,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F172A),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            if (cust.code != null)
                                              Text(
                                                cust.code!,
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: Color(0xFF64748B),
                                                ),
                                              ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: cust.statusBg,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                cust.statusLabel,
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: cust.statusFg,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 24,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cust.businessName,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1E293B),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (cust.email.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        cust.email,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    if (cust.phone != null) ...[
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          const Icon(
                                            LucideIcons.phone,
                                            size: 10,
                                            color: Color(0xFF64748B),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            cust.phone!,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 16,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cust.gstin,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF334155),
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    cust.customerType,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 12,
                              child: _buildTableCell(
                                Text(
                                  formatInr(cust.creditLimit),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                alignment: Alignment.centerRight,
                              ),
                            ),
                            Expanded(
                              flex: 12,
                              child: _buildTableCell(
                                Text(
                                  formatInr(cust.outstanding),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: cust.outstanding > 0
                                        ? const Color(0xFFDC2626)
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                                alignment: Alignment.centerRight,
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: _buildTableCell(
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFFBEB),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFFFEF3C7),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        LucideIcons.award,
                                        size: 11,
                                        color: Color(0xFFD97706),
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          '${cust.loyaltyPoints} pts',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFFB45309),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                alignment: Alignment.centerRight,
                              ),
                            ),
                            Expanded(
                              flex: 28,
                              child: Wrap(
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  InkWell(
                                    onTap: () => _openMonthlyBillModal(cust),
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFECFDF5),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.calendar,
                                            size: 12,
                                            color: Color(0xFF15803D),
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            'Monthly Bill',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF15803D),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () => _openLedgerModal(cust),
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF3E8FF),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.eye,
                                            size: 12,
                                            color: Color(0xFF7C3AED),
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            'View Ledger',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF7C3AED),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  if (isBusy)
                                    const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  else
                                    PopupMenuButton<String>(
                                      icon: const Icon(
                                        LucideIcons.moreVertical,
                                        size: 15,
                                        color: Color(0xFF94A3B8),
                                      ),
                                      padding: EdgeInsets.zero,
                                      onSelected: (val) {
                                        if (val == 'ledger') {
                                          _openLedgerModal(cust);
                                        } else if (val == 'bill') {
                                          _openMonthlyBillModal(cust);
                                        } else if (val == 'payment') {
                                          _openRecordPaymentModal(cust);
                                        } else if (val == 'edit') {
                                          _openEditCustomerModal(cust);
                                        } else if (val == 'delete') {
                                          _confirmDeleteCustomer(cust);
                                        }
                                      },
                                      itemBuilder: (ctx) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text(
                                            'Edit Customer',
                                            style: TextStyle(fontSize: 12.5),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'payment',
                                          child: Text(
                                            'Record Payment',
                                            style: TextStyle(fontSize: 12.5),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'ledger',
                                          child: Text(
                                            'View Ledger',
                                            style: TextStyle(fontSize: 12.5),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'bill',
                                          child: Text(
                                            'Monthly Bill',
                                            style: TextStyle(fontSize: 12.5),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text(
                                            'Delete Customer',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: Color(0xFFDC2626),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // MOBILE CARD LIST
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildMobileCustomersCardList(
    List<CustomerModel> items,
    CustomersState state,
  ) {
    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Center(
          child: Text(
            'No customers matching your criteria.',
            style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
          ),
        ),
      );
    }

    return Column(
      children: items.map((cust) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x04000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: cust.avatarBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        cust.avatarLetter,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: cust.avatarFg,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cust.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${cust.businessName}${cust.phone != null ? ' • ${cust.phone}' : ''}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(
                      LucideIcons.moreVertical,
                      size: 16,
                      color: Color(0xFF64748B),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    onSelected: (val) {
                      if (val == 'ledger') {
                        _openLedgerModal(cust);
                      } else if (val == 'bill') {
                        _openMonthlyBillModal(cust);
                      } else if (val == 'payment') {
                        _openRecordPaymentModal(cust);
                      } else if (val == 'edit') {
                        _openEditCustomerModal(cust);
                      } else if (val == 'delete') {
                        _confirmDeleteCustomer(cust);
                      }
                    },
                    itemBuilder: (ctx) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(
                          'Edit Customer',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'payment',
                        child: Text(
                          'Record Payment',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'ledger',
                        child: Text(
                          'View Ledger',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'bill',
                        child: Text(
                          'Monthly Bill',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Delete Customer',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: cust.statusBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      cust.statusLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: cust.statusFg,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFEF3C7)),
                    ),
                    child: Text(
                      '${cust.loyaltyPoints} pts',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'OUTSTANDING',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatInr(cust.outstanding),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: cust.outstanding > 0
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'CREDIT LIMIT',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatInr(cust.creditLimit),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openMonthlyBillModal(cust),
                      icon: const Icon(
                        LucideIcons.calendar,
                        size: 13,
                        color: Color(0xFF15803D),
                      ),
                      label: const Text(
                        'Monthly Bill',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF15803D),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFFECFDF5),
                        side: const BorderSide(color: Color(0xFFA7F3D0)),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _openLedgerModal(cust),
                      icon: const Icon(
                        LucideIcons.eye,
                        size: 13,
                        color: Color(0xFF7C3AED),
                      ),
                      label: const Text(
                        'View Ledger',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF7C3AED),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF3E8FF),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTableHeaderCell(
    String text, {
    Alignment alignment = Alignment.centerLeft,
  }) {
    return Align(
      alignment: alignment,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFF64748B),
          letterSpacing: 0.4,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildTableCell(
    Widget child, {
    Alignment alignment = Alignment.centerLeft,
  }) {
    return Align(alignment: alignment, child: child);
  }

  // ═══════════════════════════════════════════════════════════════════
  // TAB 2: AGING & COLLECTION REPORTS (100% API-DERIVED)
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildAgingReportsView(CustomersState state, bool isMobile) {
    final report = state.computeAgingReport();

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobile ? 14 : 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x04000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.alertTriangle,
                    color: const Color(0xFFEA580C),
                    size: isMobile ? 16 : 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Outstanding Receivables Ledger',
                      style: TextStyle(
                        fontSize: isMobile ? 13 : 14,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F172A),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              SizedBox(height: isMobile ? 12 : 18),
              if (report.overdueCustomers.isEmpty)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(isMobile ? 12 : 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.circleCheck,
                        color: const Color(0xFF16A34A),
                        size: isMobile ? 16 : 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No overdue receivables logged. All customer accounts are settled and in good standing.',
                          style: TextStyle(
                            fontSize: isMobile ? 11 : 12,
                            color: const Color(0xFF64748B),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Column(
                  children: report.overdueCustomers.take(8).map((c) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.name,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  c.phone ?? c.businessName,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatInr(c.outstanding),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => _openRecordPaymentModal(c),
                            child: const Text(
                              'Collect',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
        SizedBox(height: isMobile ? 12 : 18),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobile ? 14 : 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x04000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.clock,
                    color: const Color(0xFF0D9488),
                    size: isMobile ? 16 : 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Outstanding Aging Reports',
                      style: TextStyle(
                        fontSize: isMobile ? 13 : 14,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F172A),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              SizedBox(height: isMobile ? 12 : 18),
              Row(
                children: [
                  Expanded(
                    child: _buildAgingPill(
                      label: '0 - 15 Days',
                      value: formatInr(report.bucket0To15),
                      textColor: const Color(0xFF0284C7),
                      bgColor: const Color(0xFFE0F2FE),
                      isCompact: isMobile,
                    ),
                  ),
                  SizedBox(width: isMobile ? 8 : 10),
                  Expanded(
                    child: _buildAgingPill(
                      label: '16 – 30 Days',
                      value: formatInr(report.bucket16To30),
                      textColor: const Color(0xFFD97706),
                      bgColor: const Color(0xFFFEF3C7),
                      isCompact: isMobile,
                    ),
                  ),
                  SizedBox(width: isMobile ? 8 : 10),
                  Expanded(
                    child: _buildAgingPill(
                      label: '31+ Days',
                      value: formatInr(report.bucket31Plus),
                      textColor: const Color(0xFFDC2626),
                      bgColor: const Color(0xFFFEE2E2),
                      isCompact: isMobile,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final efficiencyPct = report.collectionEfficiencyPct;
    final rightColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobile ? 16 : 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x04000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.pieChart,
                    color: const Color(0xFF8B5CF6),
                    size: isMobile ? 16 : 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Collection Efficiency Rate',
                      style: TextStyle(
                        fontSize: isMobile ? 13 : 14,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F172A),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              SizedBox(height: isMobile ? 18 : 24),
              Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: isMobile ? 76 : 90,
                      height: isMobile ? 76 : 90,
                      child: CircularProgressIndicator(
                        value: (efficiencyPct / 100.0).clamp(0.0, 1.0),
                        strokeWidth: isMobile ? 7 : 8,
                        backgroundColor: const Color(0xFFF1F5F9),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF8B5CF6),
                        ),
                      ),
                    ),
                    Text(
                      '${efficiencyPct.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: isMobile ? 16 : 18,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF7C3AED),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: isMobile ? 16 : 24),
              Center(
                child: Text(
                  'Collection efficiency indicates recovered payments (${formatInr(report.totalCollected)}) out of overall credit sales (${formatInr(report.totalInvoiced)}).',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isMobile ? 10.5 : 11,
                    color: const Color(0xFF64748B),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: isMobile ? 12 : 18),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobile ? 14 : 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x04000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.trendingUp,
                    color: const Color(0xFF7C3AED),
                    size: isMobile ? 16 : 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Top Customer Sales Contribution',
                      style: TextStyle(
                        fontSize: isMobile ? 13 : 14,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F172A),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              SizedBox(height: isMobile ? 12 : 16),
              if (report.topContributors.isEmpty)
                const Text(
                  'No invoice sales recorded yet for customer ranking.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                )
              else
                for (var i = 0; i < report.topContributors.length; i++)
                  _buildContributionRow(
                    report.topContributors[i].customerName,
                    formatInr(report.topContributors[i].totalSales),
                    report.topContributors[i].shareRatio,
                    i == 0
                        ? const Color(0xFF8B5CF6)
                        : (i <= 2
                            ? const Color(0xFF06B6D4)
                            : const Color(0xFFA78BFA)),
                    isCompact: isMobile,
                  ),
            ],
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        children: [
          leftColumn,
          const SizedBox(height: 14),
          rightColumn,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 11, child: leftColumn),
        const SizedBox(width: 20),
        Expanded(flex: 9, child: rightColumn),
      ],
    );
  }

  Widget _buildAgingPill({
    required String label,
    required String value,
    required Color textColor,
    required Color bgColor,
    bool isCompact = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 14,
        vertical: isCompact ? 12 : 16,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isCompact ? 10 : 10.5,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: isCompact ? 4 : 6),
          Text(
            value,
            style: TextStyle(
              fontSize: isCompact ? 15 : 18,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContributionRow(
    String name,
    String amount,
    double progress,
    Color barColor, {
    bool isCompact = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isCompact ? 10 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: isCompact ? 11.5 : 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF334155),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                amount,
                style: TextStyle(
                  fontSize: isCompact ? 11.5 : 12,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: isCompact ? 5 : 6,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _StickyTabNavDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  _StickyTabNavDelegate({required this.height, required this.child});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox(height: height, child: child);
  }

  @override
  bool shouldRebuild(covariant _StickyTabNavDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

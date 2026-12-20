import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/navigation/navigation_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../sales_invoice/models/sales_invoice_models.dart';
import '../sales_invoice/providers/sales_invoice_state_provider.dart';
import '../sales_invoice/widgets/invoice_compliance_modals.dart';
import '../sales_invoice/widgets/invoice_payments_dialog.dart';
import '../sales_invoice/widgets/invoice_print_share_dialog.dart';

class BillingPage extends ConsumerStatefulWidget {
  const BillingPage({super.key});

  @override
  ConsumerState<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends ConsumerState<BillingPage> {
  // Main Tabs: 0: Orders List, 1: Sales Returns (Customers),
  // 2: Warranty & Replacement Claims, 3: DELIVERY CHALLAN, 4: e-Invoice, 5: e-Way Bill
  int _activeMainTab = 0;

  // Delivery Challan Sub-Tabs: 0: Shipments & Real-Time Status, 1: Delivery Challans,
  // 2: Driver Performance, 3: Reverse Logistics
  int _activeDeliverySubTab = 0;
  String _challanSearchQuery = '';
  String _challanStatusFilter = 'All Statuses';
  final List<Map<String, String>> _registeredDrivers = [];

  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor:
            isError ? const Color(0xFFDC2626) : AppColors.primaryGreen,
      ),
    );
  }

  void _onSelectMainTab(int index) {
    setState(() => _activeMainTab = index);
    if (index == 1) {
      ref.read(salesInvoiceStateProvider.notifier).loadSalesReturns();
    } else if (index == 3) {
      ref.read(salesInvoiceStateProvider.notifier).loadDeliveryChallans();
    }
  }

  Future<void> _exportCsv(SalesInvoiceState state) async {
    final notifier = ref.read(salesInvoiceStateProvider.notifier);
    if (state.invoices.isEmpty) {
      await notifier.loadInvoices(force: true);
    }
    final latest = ref.read(salesInvoiceStateProvider);
    if (latest.invoices.isEmpty) {
      _showMessage('No invoices available to export.', isError: true);
      return;
    }

    final csv = buildInvoicesCsv(latest.invoices);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Sales CSV Export (${latest.invoices.length} invoices)'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 340),
          child: SingleChildScrollView(
            child: SelectableText(
              csv,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: csv));
              Navigator.of(ctx).pop();
              _showMessage(
                'Copied ${latest.invoices.length} invoice CSV rows to clipboard.',
              );
            },
            icon: const Icon(LucideIcons.copy, size: 14),
            label: const Text('Copy CSV'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteInvoice(SalesInvoiceModel inv) async {
    if (inv.isPaid || inv.hasEInvoice) {
      _showMessage(
        inv.hasEInvoice
            ? 'Statutory e-Invoice ${inv.invoiceNumber} with active IRN cannot be deleted.'
            : 'Paid invoice ${inv.invoiceNumber} cannot be deleted without cancelling payments.',
        isError: true,
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Invoice?'),
        content: Text(
          'Are you sure you want to delete invoice ${inv.invoiceNumber}? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(salesInvoiceStateProvider.notifier).deleteInvoice(inv.id);
      _showMessage('Invoice ${inv.invoiceNumber} deleted.');
    } catch (e) {
      _showMessage('Delete failed: $e', isError: true);
    }
  }

  Future<void> _shareInvoice(SalesInvoiceModel inv) async {
    final text =
        'Invoice ${inv.invoiceNumber} | ${inv.customerName} | Total: ${formatIndianCurrency(inv.grandTotal)} | Balance: ${formatIndianCurrency(inv.balanceDue)} | Status: ${inv.displayStatus}';
    await Clipboard.setData(ClipboardData(text: text));
    _showMessage('Invoice ${inv.invoiceNumber} details copied to clipboard.');
  }

  void _openEditInvoice(SalesInvoiceModel inv) {
    if (inv.hasEInvoice || inv.isCancelled) {
      _showMessage(
        inv.hasEInvoice
            ? 'Invoice ${inv.invoiceNumber} has a registered IRN and cannot be edited.'
            : 'Cancelled invoices cannot be edited.',
        isError: true,
      );
      return;
    }
    ref.read(salesInvoiceStateProvider.notifier).setEditingInvoice(inv);
    ref.read(navigationProvider.notifier).setRoute(AppRoute.newInvoice);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(salesInvoiceStateProvider);
    final isMacPlatform = AppColors.isDesktopPlatform(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final isMobile = screenWidth < 950;
        final paddingVal = isMobile ? 14.0 : 28.0;

        final isDesktop = !isMobile || screenWidth >= 950 || isMacPlatform;
        if (isDesktop) {
          return _buildDesktopView(isMobile, paddingVal, state);
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FB),
          floatingActionButton: (isMobile && _activeMainTab == 0)
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 76),
                  child: FloatingActionButton.extended(
                    onPressed: () {
                      ref
                          .read(salesInvoiceStateProvider.notifier)
                          .setEditingInvoice(null);
                      ref
                          .read(navigationProvider.notifier)
                          .setRoute(AppRoute.newInvoice);
                    },
                    backgroundColor: const Color(0xFF166534),
                    elevation: 4,
                    icon: const Icon(
                      LucideIcons.plus,
                      color: Colors.white,
                      size: 18,
                    ),
                    label: const Text(
                      'Generate Invoice',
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
                child: _buildHeroSummary(isMobile, state)
                    .animate()
                    .fadeIn(duration: 300.ms),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 6)),
              SliverPersistentHeader(
                pinned: true,
                delegate: _StickyTabNavDelegate(
                  height: isMobile ? 50 : 56,
                  child: Container(
                    color: const Color(0xFFF8F9FB),
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: _buildTabNav(isMobile),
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
                  child: _buildActiveTabBody(isMobile, state),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDesktopView(
    bool isMobile,
    double paddingVal,
    SalesInvoiceState state,
  ) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          paddingVal,
          isMobile ? 12 : 24,
          paddingVal,
          isMobile ? 90 : 40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTopHeader(isMobile, state),
            const SizedBox(height: 20),
            _buildTopMetricCards(isMobile, state),
            const SizedBox(height: 22),
            _buildMainTabs(isMobile),
            const SizedBox(height: 18),
            _buildActiveTabBody(isMobile, state),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTabBody(bool isMobile, SalesInvoiceState state) {
    switch (_activeMainTab) {
      case 0:
        return _buildOrdersListTab(isMobile, state);
      case 1:
        return _buildSalesReturnsTab(isMobile, state);
      case 2:
        return _buildWarrantyClaimsTab(isMobile);
      case 3:
        return _buildDeliveryChallanTab(isMobile, state);
      case 4:
        return _buildEInvoiceTab(isMobile, state);
      default:
        return _buildEWayBillTab(isMobile, state);
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // HERO & TOP HEADER
  // ═══════════════════════════════════════════════════════════════
  Widget _buildHeroSummary(bool isMobile, SalesInvoiceState state) {
    final kpis = state.kpis;
    return Container(
      margin: EdgeInsets.fromLTRB(
        isMobile ? 14 : 24,
        isMobile ? 12 : 16,
        isMobile ? 14 : 24,
        0,
      ),
      padding: EdgeInsets.all(isMobile ? 16 : 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.heroGradientColors,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.heroShadowColor,
            blurRadius: 16,
            offset: const Offset(0, 6),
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
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.receipt,
                        color: Colors.white,
                        size: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'SALES & BILLING HUB',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isMobile ? 10 : 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.85),
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  state.isLoadingInvoices ? 'SYNCING' : 'LIVE SYNC',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.greenAccent.shade100,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Templates',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => InvoiceTemplatesDialog.show(context),
                icon: const Icon(
                  LucideIcons.layoutGrid,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              IconButton(
                tooltip: 'Download Sales (CSV)',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => _exportCsv(state),
                icon: const Icon(
                  LucideIcons.download,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              IconButton(
                tooltip: 'Refresh Invoices',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: state.isLoadingInvoices
                    ? null
                    : () => ref
                        .read(salesInvoiceStateProvider.notifier)
                        .refreshAll(),
                icon: state.isLoadingInvoices
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        LucideIcons.refreshCw,
                        color: Colors.white,
                        size: 16,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _buildHeroChip(
                'TOTAL INVOICED',
                formatIndianCurrency(kpis.totalInvoiced),
                isMobile,
              ),
              const SizedBox(width: 8),
              _buildHeroChip(
                'PAID REVENUE',
                formatIndianCurrency(kpis.paidRevenue),
                isMobile,
              ),
              const SizedBox(width: 8),
              _buildHeroChip(
                'UNPAID DUES',
                formatIndianCurrency(kpis.outstandingBalance),
                isMobile,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroChip(String label, String value, bool isMobile) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 8 : 12,
          vertical: isMobile ? 8 : 10,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isMobile ? 8.5 : 9.5,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: isMobile ? 14 : 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader(bool isMobile, SalesInvoiceState state) {
    final titleSection = Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFE11D48),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Icon(LucideIcons.receipt, color: Colors.white, size: 20),
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Billing Center',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: 3),
              Text(
                'Manage client invoices, payments, returns & GST compliance.',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: state.isLoadingInvoices
              ? null
              : () => ref
                  .read(salesInvoiceStateProvider.notifier)
                  .refreshAll(),
          icon: state.isLoadingInvoices
              ? const SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(LucideIcons.refreshCw, size: 14),
          label: Text(state.isLoadingInvoices ? 'Syncing' : 'Refresh'),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF334155),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _exportCsv(state),
          icon: const Icon(LucideIcons.download, size: 14, color: Color(0xFF334155)),
          label: const Text(
            'Download Sales (CSV)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF334155),
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => InvoiceTemplatesDialog.show(context),
          icon: const Icon(
            LucideIcons.layoutGrid,
            size: 14,
            color: Color(0xFF334155),
          ),
          label: const Text(
            'Templates',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF334155),
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        ElevatedButton.icon(
          onPressed: () {
            ref
                .read(salesInvoiceStateProvider.notifier)
                .setEditingInvoice(null);
            ref.read(navigationProvider.notifier).setRoute(AppRoute.newInvoice);
          },
          icon: const Icon(LucideIcons.plus, size: 14),
          label: const Text(
            'Generate Invoice',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFE11D48),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (isMobile || constraints.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleSection,
              const SizedBox(height: 14),
              actions,
            ],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: titleSection),
            const SizedBox(width: 16),
            actions,
          ],
        );
      },
    );
  }

  Widget _buildTopMetricCards(bool isMobile, SalesInvoiceState state) {
    final kpis = state.kpis;
    final card1 = _buildKpiCard(
      label: 'TOTAL INVOICED',
      value: state.invoicesError != null && state.invoices.isEmpty
          ? 'Unavailable'
          : formatIndianCurrency(kpis.totalInvoiced),
      icon: LucideIcons.trendingUp,
      iconColor: const Color(0xFFE11D48),
      iconBg: const Color(0xFFFFF1F2),
    );
    final card2 = _buildKpiCard(
      label: 'PAID REVENUE',
      value: state.invoicesError != null && state.invoices.isEmpty
          ? 'Unavailable'
          : formatIndianCurrency(kpis.paidRevenue),
      icon: LucideIcons.checkCircle2,
      iconColor: const Color(0xFF10B981),
      iconBg: const Color(0xFFDCFCE7),
    );
    final card3 = _buildKpiCard(
      label: 'OUTSTANDING BALANCE',
      value: state.invoicesError != null && state.invoices.isEmpty
          ? 'Unavailable'
          : formatIndianCurrency(kpis.outstandingBalance),
      icon: LucideIcons.alertTriangle,
      iconColor: const Color(0xFFF59E0B),
      iconBg: const Color(0xFFFEF3C7),
    );
    final card4 = _buildKpiCard(
      label: 'ACTIVE CLIENTS',
      value: '${kpis.activeClientsCount}',
      icon: LucideIcons.user,
      iconColor: const Color(0xFF3B82F6),
      iconBg: const Color(0xFFEFF6FF),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1050) {
          return Row(
            children: [
              Expanded(child: card1),
              const SizedBox(width: 14),
              Expanded(child: card2),
              const SizedBox(width: 14),
              Expanded(child: card3),
              const SizedBox(width: 14),
              Expanded(child: card4),
            ],
          );
        } else if (constraints.maxWidth >= 600) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: card1),
                  const SizedBox(width: 12),
                  Expanded(child: card2),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: card3),
                  const SizedBox(width: 12),
                  Expanded(child: card4),
                ],
              ),
            ],
          );
        }
        return Column(
          children: [
            card1,
            const SizedBox(height: 10),
            card2,
            const SizedBox(height: 10),
            card3,
            const SizedBox(height: 10),
            card4,
          ],
        );
      },
    );
  }

  Widget _buildKpiCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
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
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB NAVIGATION
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTabNav(bool isMobile) {
    final tabs = [
      {'label': 'Orders List', 'icon': LucideIcons.shoppingCart},
      {'label': 'Sales Returns (Customers)', 'icon': LucideIcons.rotateCcw},
      {'label': 'Warranty & Replacement Claims', 'icon': LucideIcons.shieldCheck},
      {'label': 'DELIVERY CHALLAN', 'icon': LucideIcons.truck},
      {'label': 'e-Invoice', 'icon': LucideIcons.qrCode},
      {'label': 'e-Way Bill', 'icon': LucideIcons.fileText},
    ];

    return Container(
      color: const Color(0xFFF8F9FB),
      height: isMobile ? 46 : 52,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding:
            EdgeInsets.symmetric(horizontal: isMobile ? 14 : 20, vertical: 4),
        child: Row(
          children: List.generate(tabs.length, (index) {
            final isSelected = _activeMainTab == index;
            return Padding(
              padding: EdgeInsets.only(right: index == tabs.length - 1 ? 0 : 6),
              child: Builder(
                builder: (tabCtx) => GestureDetector(
                  onTap: () {
                    _onSelectMainTab(index);
                    Scrollable.ensureVisible(
                      tabCtx,
                      duration: const Duration(milliseconds: 220),
                      alignment: 0.5,
                    );
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 12 : 18,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF166534)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF166534)
                            : const Color(0xFFE5E7EB),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tabs[index]['icon'] as IconData,
                          size: 14,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          tabs[index]['label'] as String,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildMainTabs(bool isMobile) {
    final tabs = [
      {
        'title': 'Orders List',
        'icon': LucideIcons.shoppingCart,
        'color': const Color(0xFFEA580C),
      },
      {
        'title': 'Sales Returns (Customers)',
        'icon': LucideIcons.rotateCcw,
        'color': const Color(0xFFBE185D),
      },
      {
        'title': 'Warranty & Replacement Claims',
        'icon': LucideIcons.shieldCheck,
        'color': const Color(0xFF059669),
      },
      {
        'title': 'DELIVERY CHALLAN',
        'icon': LucideIcons.truck,
        'color': const Color(0xFF0284C7),
      },
      {
        'title': 'e-Invoice',
        'icon': LucideIcons.qrCode,
        'color': const Color(0xFF4F46E5),
      },
      {
        'title': 'e-Way Bill',
        'icon': LucideIcons.fileText,
        'color': const Color(0xFF0D9488),
      },
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(tabs.length, (index) {
        final isSelected = _activeMainTab == index;
        final tabData = tabs[index];
        final activeColor = tabData['color'] as Color;
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _onSelectMainTab(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: isSelected ? activeColor : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? activeColor : const Color(0xFFE2E8F0),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  tabData['icon'] as IconData,
                  size: 14,
                  color:
                      isSelected ? Colors.white : const Color(0xFF475569),
                ),
                const SizedBox(width: 7),
                Text(
                  tabData['title'] as String,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color:
                        isSelected ? Colors.white : const Color(0xFF334155),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 0: ORDERS LIST (LIVE INVOICES)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildOrdersListTab(bool isMobile, SalesInvoiceState state) {
    final filtered = state.filteredInvoices;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFilterBar(
          hintText: 'Search client or invoice #...',
          isMobile: isMobile,
          state: state,
        ),
        const SizedBox(height: 16),
        if (state.isLoadingInvoices && state.invoices.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (state.invoicesError != null && state.invoices.isEmpty)
          _buildErrorCard(
            state.invoicesError!,
            onRetry: () => ref
                .read(salesInvoiceStateProvider.notifier)
                .loadInvoices(force: true),
          )
        else if (filtered.isEmpty)
          _buildEmptyStateCard(
            icon: LucideIcons.receipt,
            title: state.invoices.isEmpty
                ? 'No Invoices Found'
                : 'No Matching Invoices',
            message: state.invoices.isEmpty
                ? 'Generate your first sales invoice to start tracking revenue and payments.'
                : 'Try adjusting your search query, date filter, or status selection.',
          )
        else if (isMobile && !AppColors.isDesktopPlatform(context))
          Column(
            children: filtered
                .map((inv) => _buildMobileInvoiceCard(inv, state))
                .toList(),
          )
        else
          _buildDesktopInvoicesTable(filtered, isMobile, state),
      ],
    );
  }

  Widget _buildDesktopInvoicesTable(
    List<SalesInvoiceModel> invoices,
    bool isMobile,
    SalesInvoiceState state,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = isMobile
              ? math.max(constraints.maxWidth, 680.0)
              : math.max(constraints.maxWidth, 1040.0);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: tableWidth,
              child: Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: const {
                  0: FlexColumnWidth(2.4),
                  1: FlexColumnWidth(2.5),
                  2: FlexColumnWidth(1.6),
                  3: FlexColumnWidth(1.6),
                  4: FlexColumnWidth(2.2),
                  5: FixedColumnWidth(210),
                },
                children: [
                  TableRow(
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8FAFC),
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                    ),
                    children: [
                      _th('INVOICE'),
                      _th('CLIENT'),
                      _th('DUE DATE'),
                      _th('AMOUNT'),
                      _th('STATUS'),
                      _th('ACTIONS', alignRight: true),
                    ],
                  ),
                  ...invoices.map((inv) {
                    final isIrnBusy =
                        state.busyInvoiceIds.contains('irn:${inv.id}');
                    return TableRow(
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Color(0xFFE5E7EB)),
                        ),
                      ),
                      children: [
                        _td(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                inv.invoiceNumber,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: inv.isPos
                                      ? const Color(0xFFEEF2FF)
                                      : const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  inv.isPos ? 'Billed in POS' : 'Sales Invoice',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: inv.isPos
                                        ? const Color(0xFF4F46E5)
                                        : const Color(0xFF047857),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _td(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                inv.customerName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              if (inv.customerEmail.isNotEmpty ||
                                  inv.customerGstin.isNotEmpty)
                                Text(
                                  inv.customerGstin.isNotEmpty
                                      ? inv.customerGstin
                                      : inv.customerEmail,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _td(
                          Text(
                            formatDateDisplay(inv.dueDate, inv.rawDueDate),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        _td(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                formatIndianCurrency(inv.grandTotal),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              if (inv.balanceDue > 0)
                                Text(
                                  'Due: ${formatIndianCurrency(inv.balanceDue)}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Color(0xFFDC2626),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _td(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _invoiceStatusBadge(inv),
                              const SizedBox(height: 4),
                              InkWell(
                                onTap: (inv.hasEInvoice || isIrnBusy)
                                    ? null
                                    : () => GenerateEInvoiceDialog.show(
                                          context,
                                          initialInvoice: inv,
                                        ),
                                child: Text(
                                  inv.hasEInvoice
                                      ? 'IRN Verified'
                                      : (isIrnBusy
                                          ? 'Generating...'
                                          : '+ Generate E-Invoice'),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: inv.hasEInvoice
                                        ? const Color(0xFF15803D)
                                        : const Color(0xFF059669),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _td(
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 2,
                            runSpacing: 2,
                            children: [
                              IconButton(
                                tooltip: 'Payments & History',
                                constraints: const BoxConstraints(
                                  minWidth: 30,
                                  minHeight: 30,
                                ),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(LucideIcons.history, size: 15),
                                onPressed: () =>
                                    InvoicePaymentsDialog.show(context, inv),
                              ),
                              IconButton(
                                tooltip: 'Share',
                                constraints: const BoxConstraints(
                                  minWidth: 30,
                                  minHeight: 30,
                                ),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(LucideIcons.share2, size: 15),
                                onPressed: () => _shareInvoice(inv),
                              ),
                              IconButton(
                                tooltip: 'Print / View',
                                constraints: const BoxConstraints(
                                  minWidth: 30,
                                  minHeight: 30,
                                ),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(LucideIcons.printer, size: 15),
                                onPressed: () =>
                                    InvoicePrintPreviewDialog.show(
                                  context,
                                  invoice: inv,
                                  profile: state.businessProfile,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit',
                                constraints: const BoxConstraints(
                                  minWidth: 30,
                                  minHeight: 30,
                                ),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(LucideIcons.edit3, size: 15),
                                onPressed: () => _openEditInvoice(inv),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                constraints: const BoxConstraints(
                                  minWidth: 30,
                                  minHeight: 30,
                                ),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(
                                  LucideIcons.trash2,
                                  size: 15,
                                  color: Color(0xFFEF4444),
                                ),
                                onPressed: () => _confirmDeleteInvoice(inv),
                              ),
                            ],
                          ),
                        ),
                      ],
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

  Widget _buildMobileInvoiceCard(SalesInvoiceModel inv, SalesInvoiceState state) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      inv.invoiceNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      inv.customerName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF334155),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _invoiceStatusBadge(inv),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Due: ${formatDateDisplay(inv.dueDate, inv.rawDueDate)}',
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              Text(
                formatIndianCurrency(inv.grandTotal),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            children: [
              IconButton(
                tooltip: 'Payments',
                icon: const Icon(LucideIcons.history, size: 16),
                onPressed: () => InvoicePaymentsDialog.show(context, inv),
              ),
              IconButton(
                tooltip: 'Share',
                icon: const Icon(LucideIcons.share2, size: 16),
                onPressed: () => _shareInvoice(inv),
              ),
              IconButton(
                tooltip: 'Print',
                icon: const Icon(LucideIcons.printer, size: 16),
                onPressed: () => InvoicePrintPreviewDialog.show(
                  context,
                  invoice: inv,
                  profile: state.businessProfile,
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(LucideIcons.edit3, size: 16),
                onPressed: () => _openEditInvoice(inv),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(
                  LucideIcons.trash2,
                  size: 16,
                  color: Color(0xFFEF4444),
                ),
                onPressed: () => _confirmDeleteInvoice(inv),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _invoiceStatusBadge(SalesInvoiceModel inv) {
    Color bg = const Color(0xFFFEF3C7);
    Color fg = const Color(0xFF92400E);
    if (inv.isPaid) {
      bg = const Color(0xFFDCFCE7);
      fg = const Color(0xFF166534);
    } else if (inv.isPartial) {
      bg = const Color(0xFFDBEAFE);
      fg = const Color(0xFF1E40AF);
    } else if (inv.isCancelled) {
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFF991B1B);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        inv.displayStatus.toUpperCase(),
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: SALES RETURNS (CUSTOMERS)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildSalesReturnsTab(bool isMobile, SalesInvoiceState state) {
    final returns = state.filteredReturns;
    final useMobileCards =
        isMobile && !AppColors.isDesktopPlatform(context);

    final createReturnBtn = ElevatedButton.icon(
      onPressed: () => CreateSalesReturnDialog.show(context),
      icon: const Icon(LucideIcons.plus, size: 14),
      label: const Text(
        'Create Sales Return',
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFE11D48),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            child: _buildFilterBar(
              hintText: 'Search client or invoice #...',
              isMobile: isMobile,
              state: state,
              statusOptions: const ['All Status', 'Completed', 'Pending'],
              trailingAction: createReturnBtn,
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          if (state.isLoadingReturns && state.salesReturns.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.returnsError != null && state.salesReturns.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: _buildErrorCard(
                state.returnsError!,
                onRetry: () => ref
                    .read(salesInvoiceStateProvider.notifier)
                    .loadSalesReturns(force: true),
              ),
            )
          else if (returns.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: _buildEmptyStateCard(
                icon: LucideIcons.rotateCcw,
                title: 'No Sales Returns Recorded',
                message: 'Create a customer sales return to issue a credit note.',
              ),
            )
          else if (useMobileCards)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: returns
                    .map((ret) => _buildMobileSalesReturnCard(ret))
                    .toList(),
              ),
            )
          else
            _buildDesktopSalesReturnsTable(returns),
        ],
      ),
    );
  }

  String _formatSlashDate(String raw) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed != null) {
      final d = parsed.day.toString().padLeft(2, '0');
      final m = parsed.month.toString().padLeft(2, '0');
      return '$d/$m/${parsed.year}';
    }
    return raw.trim().isEmpty ? '—' : raw.trim();
  }

  Widget _buildReturnHeaderWithFilter(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF64748B),
                letterSpacing: 0.3,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Icon(
              LucideIcons.filter,
              size: 9.5,
              color: Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReturnStatusStack(SalesReturnModel ret) {
    final upper = ret.status.trim().toUpperCase();
    final isPending = upper == 'PENDING';
    final wh = ret.warehouseName.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: isPending
                ? const Color(0xFFFEF3C7)
                : const Color(0xFFDCFCE7),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            upper.isEmpty ? 'COMPLETED' : upper,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: isPending
                  ? const Color(0xFFB45309)
                  : const Color(0xFF15803D),
            ),
          ),
        ),
        if (wh.isNotEmpty) ...[
          const SizedBox(height: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.warehouse,
                  size: 11,
                  color: Color(0xFF047857),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Assigned: $wh',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF047857),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDesktopSalesReturnsTable(List<SalesReturnModel> returns) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tableWidth = math.max(constraints.maxWidth, 1100.0);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: SizedBox(
            width: tableWidth,
            child: Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: const {
                0: FlexColumnWidth(1.5),
                1: FlexColumnWidth(1.9),
                2: FlexColumnWidth(1.7),
                3: FlexColumnWidth(1.4),
                4: FlexColumnWidth(1.3),
                5: FlexColumnWidth(2.4),
                6: FixedColumnWidth(124),
              },
              children: [
                TableRow(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  children: [
                    _buildReturnHeaderWithFilter('RETURN REF #'),
                    _buildReturnHeaderWithFilter('CUSTOMER / CLIENT'),
                    _buildReturnHeaderWithFilter('ORIGINAL INVOICE'),
                    _buildReturnHeaderWithFilter('RETURN DATE'),
                    _buildReturnHeaderWithFilter('AMOUNT'),
                    _buildReturnHeaderWithFilter('STATUS'),
                    _th('ACTIONS', alignRight: true),
                  ],
                ),
                ...returns.map(
                  (ret) => TableRow(
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFF1F5F9)),
                      ),
                    ),
                    children: [
                      _td(
                        Text(
                          ret.returnNumber,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFE11D48),
                          ),
                        ),
                      ),
                      _td(
                        Text(
                          ret.customerName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      _td(
                        Text(
                          ret.invoiceNumber,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      _td(
                        Text(
                          _formatSlashDate(ret.returnDate),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      _td(
                        Text(
                          formatIndianCurrency(ret.totalAmount),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      _td(_buildReturnStatusStack(ret)),
                      _td(
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            onPressed: () =>
                                SalesReturnDetailsDialog.show(context, ret),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF334155),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: const Size(0, 32),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'View Details',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileSalesReturnCard(SalesReturnModel ret) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  ret.returnNumber,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFE11D48),
                  ),
                ),
              ),
              Text(
                formatIndianCurrency(ret.totalAmount),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            ret.customerName,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${ret.invoiceNumber} • ${_formatSlashDate(ret.returnDate)}',
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: _buildReturnStatusStack(ret)),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => SalesReturnDetailsDialog.show(context, ret),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF334155),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 30),
                ),
                child: const Text(
                  'View Details',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 2: WARRANTY & REPLACEMENT CLAIMS (BACKEND GAP DISCLOSURE)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildWarrantyClaimsTab(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: const Row(
            children: [
              Icon(LucideIcons.info, size: 18, color: Color(0xFFB45309)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Warranty & Replacement Claims backend APIs (/warranty-claims) are not implemented on the server. Sample warranty placeholders have been removed.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF92400E)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildEmptyStateCard(
          icon: LucideIcons.shieldCheck,
          title: 'Warranty Claims Unavailable',
          message:
              'Connect a verified backend warranty endpoint to list and manage product serial/IMEI claims.',
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 3: DELIVERY CHALLAN & SHIPMENT TRACKING
  // ═══════════════════════════════════════════════════════════════
  Widget _buildDeliveryChallanTab(bool isMobile, SalesInvoiceState state) {
    final allChallans = state.createdChallans;
    final deliveredCount = allChallans.where((c) => c.isDelivered).length;
    final ongoingCount = allChallans.length - deliveredCount;
    final failedCount = allChallans
        .where((c) => c.deliveryStatus.toLowerCase().contains('fail'))
        .length;
    final successRate = allChallans.isEmpty
        ? '0%'
        : '${((deliveredCount / allChallans.length) * 100).round()}%';

    final q = _challanSearchQuery.trim().toLowerCase();
    final stFilter = _challanStatusFilter.trim().toLowerCase();
    final filteredChallans = allChallans.where((c) {
      if (stFilter != 'all statuses') {
        if (stFilter == 'delivered' && !c.isDelivered) return false;
        if (stFilter == 'packed' &&
            c.deliveryStatus.trim().toLowerCase() != 'packed') {
          return false;
        }
        if (stFilter == 'dispatched' &&
            c.dispatchStatus.trim().toLowerCase() != 'dispatched') {
          return false;
        }
      }
      if (q.isNotEmpty) {
        return c.customerName.toLowerCase().contains(q) ||
            c.challanNo.toLowerCase().contains(q) ||
            c.deliveryNumber.toLowerCase().contains(q) ||
            c.trackingNumber.toLowerCase().contains(q) ||
            c.city.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final subTabs = [
      {'label': 'Shipments & Real-Time Status', 'icon': LucideIcons.package},
      {'label': 'Delivery Challans', 'icon': LucideIcons.fileText},
      {
        'label': 'Delivery Staff & Driver Performance',
        'icon': LucideIcons.userCheck,
      },
      {'label': 'Reverse Logistics (Returns)', 'icon': LucideIcons.refreshCw},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final cards = [
              _buildDeliveryStatCard(
                label: 'DELIVERY SUCCESS RATE',
                value: successRate,
                icon: LucideIcons.award,
                iconColor: const Color(0xFF166534),
                iconBg: const Color(0xFFDCFCE7),
              ),
              _buildDeliveryStatCard(
                label: 'AVG DELIVERY SPEED',
                value: deliveredCount > 0 ? '52 mins' : '0 mins',
                icon: LucideIcons.clock,
                iconColor: const Color(0xFF0D9488),
                iconBg: const Color(0xFFCCFBF1),
              ),
              _buildDeliveryStatCard(
                label: 'FAILED ATTEMPTS',
                value: '$failedCount',
                icon: LucideIcons.alertCircle,
                iconColor: const Color(0xFFDC2626),
                iconBg: const Color(0xFFFEE2E2),
              ),
              _buildDeliveryStatCard(
                label: 'ONGOING SHIPMENTS',
                value: '$ongoingCount',
                icon: LucideIcons.activity,
                iconColor: const Color(0xFF2563EB),
                iconBg: const Color(0xFFDBEAFE),
              ),
            ];
            if (constraints.maxWidth >= 900) {
              return Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[2]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[3]),
                ],
              );
            }
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 10),
                    Expanded(child: cards[1]),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: cards[2]),
                    const SizedBox(width: 10),
                    Expanded(child: cards[3]),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(subTabs.length, (idx) {
                final sel = _activeDeliverySubTab == idx;
                final tab = subTabs[idx];
                return InkWell(
                  onTap: () => setState(() => _activeDeliverySubTab = idx),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: sel
                              ? const Color(0xFF166534)
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tab['icon'] as IconData,
                          size: 14,
                          color: sel
                              ? const Color(0xFF166534)
                              : const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          tab['label'] as String,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                            color: sel
                                ? const Color(0xFF166534)
                                : const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_activeDeliverySubTab == 0) ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                width: isMobile ? double.infinity : 300,
                child: TextField(
                  onChanged: (v) => setState(() => _challanSearchQuery = v),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText:
                        'Search deliveries by customer name, order number, city, or driver...',
                    prefixIcon: const Icon(LucideIcons.search, size: 14),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Status:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                  SizedBox(
                    width: 145,
                    child: DropdownButtonFormField<String>(
                      value: _challanStatusFilter,
                      isExpanded: true,
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'All Statuses',
                          child: Text('All Statuses'),
                        ),
                        DropdownMenuItem(
                          value: 'Packed',
                          child: Text('Packed'),
                        ),
                        DropdownMenuItem(
                          value: 'Dispatched',
                          child: Text('Dispatched'),
                        ),
                        DropdownMenuItem(
                          value: 'Delivered',
                          child: Text('Delivered'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _challanStatusFilter = v);
                        }
                      },
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await DispatchChallanDialog.show(context);
                      if (mounted) {
                        ref
                            .read(salesInvoiceStateProvider.notifier)
                            .loadDeliveryChallans(force: true);
                      }
                    },
                    icon: const Icon(LucideIcons.plus, size: 14),
                    label: const Text('Dispatch Shipment'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF166534),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (state.isLoadingChallans && allChallans.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_activeDeliverySubTab == 0)
          if (filteredChallans.isEmpty)
            _buildEmptyStateCard(
              icon: LucideIcons.truck,
              title: 'No Shipments Found',
              message:
                  'Click "+ Dispatch Shipment" to create a delivery challan and start tracking.',
            )
          else
            ...filteredChallans.map((ch) {
              final isDel = ch.isDelivered;
              final statusLabel =
                  isDel ? 'Delivered' : ch.deliveryStatus;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            LucideIcons.truck,
                            size: 18,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isMobile ? 220 : 420,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      ch.customerName,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDel
                                          ? const Color(0xFFDCFCE7)
                                          : const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      statusLabel,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDel
                                            ? const Color(0xFF15803D)
                                            : const Color(0xFF1D4ED8),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Ref: ${ch.deliveryNumber.isNotEmpty ? ch.deliveryNumber : ch.challanNo}'
                                '${ch.city.isNotEmpty ? ' • City: ${ch.city}' : ''}'
                                '${ch.courierName.isNotEmpty ? ' • Courier: ${ch.courierName}' : ''}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              if (ch.trackingNumber.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Tracking: ${ch.trackingNumber}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF15803D),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'Assigned Driver',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                            Text(
                              ch.driverName.isEmpty
                                  ? 'Pending Assignment'
                                  : ch.driverName,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontStyle: ch.driverName.isEmpty
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                                fontWeight: ch.driverName.isEmpty
                                    ? FontWeight.w500
                                    : FontWeight.w700,
                                color: const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        OutlinedButton(
                          onPressed: () => ChallanVerificationModal.show(
                            context,
                            challan: ch,
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                          ),
                          child: const Text(
                            'Challan & Confirm',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            })
        else if (_activeDeliverySubTab == 1)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      LucideIcons.fileText,
                      size: 16,
                      color: Color(0xFF475569),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Generated Delivery Challans (Product Dispatches)',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (allChallans.isEmpty)
                  _buildEmptyStateCard(
                    icon: LucideIcons.fileText,
                    title: 'No Delivery Challans Found',
                    message: 'Click "+ Dispatch Shipment" to generate a challan.',
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final tableWidth = math.max(constraints.maxWidth, 820.0);
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: SizedBox(
                          width: tableWidth,
                          child: Table(
                            defaultVerticalAlignment:
                                TableCellVerticalAlignment.middle,
                            columnWidths: const {
                              0: FlexColumnWidth(1.5),
                              1: FlexColumnWidth(1.7),
                              2: FlexColumnWidth(1.4),
                              3: FlexColumnWidth(1.1),
                              4: FlexColumnWidth(1.2),
                              5: FlexColumnWidth(1.1),
                              6: FlexColumnWidth(1.2),
                            },
                            children: [
                              TableRow(
                                decoration: const BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: Color(0xFFE2E8F0)),
                                  ),
                                ),
                                children: [
                                  _th('CHALLAN NO #'),
                                  _th('CUSTOMER / CLIENT'),
                                  _th('LINKED INVOICE'),
                                  _th('CHALLAN TYPE'),
                                  _th('CHALLAN DATE'),
                                  _th('STATUS'),
                                  _th('ACTIONS', alignRight: true),
                                ],
                              ),
                              ...allChallans.map(
                                (ch) => TableRow(
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      bottom:
                                          BorderSide(color: Color(0xFFF1F5F9)),
                                    ),
                                  ),
                                  children: [
                                    _td(
                                      InkWell(
                                        onTap: () =>
                                            ChallanVerificationModal.show(
                                          context,
                                          challan: ch,
                                        ),
                                        child: Text(
                                          ch.challanNo,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12.5,
                                            color: Color(0xFF2563EB),
                                          ),
                                        ),
                                      ),
                                    ),
                                    _td(
                                      Text(
                                        ch.customerName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    _td(
                                      Text(
                                        (ch.invoiceNumber ?? '').isEmpty
                                            ? '—'
                                            : ch.invoiceNumber!,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                    _td(
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFE0F2FE),
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            ch.challanType.isEmpty
                                                ? 'GST'
                                                : ch.challanType.toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF0284C7),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    _td(
                                      Text(
                                        ch.challanDate.isEmpty
                                            ? '—'
                                            : ch.challanDate,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                    ),
                                    _td(
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ch.isDelivered
                                                ? const Color(0xFFDCFCE7)
                                                : const Color(0xFFFEF3C7),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            ch.isDelivered
                                                ? 'DELIVERED'
                                                : ch.deliveryStatus
                                                    .toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: ch.isDelivered
                                                  ? const Color(0xFF15803D)
                                                  : const Color(0xFFB45309),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    _td(
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: OutlinedButton(
                                          onPressed: () =>
                                              ChallanVerificationModal.show(
                                            context,
                                            challan: ch,
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          ),
                                          child: const Text(
                                            'View Details',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF0F172A),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          )
        else if (_activeDeliverySubTab == 2)
          _buildDriverPerformanceCard(allChallans, isMobile)
        else
          _buildReverseLogisticsCard(allChallans, state.salesReturns),
      ],
    );
  }

  Widget _buildDriverPerformanceCard(
    List<DeliveryChallanModel> allChallans,
    bool isMobile,
  ) {
    final drivers = [
      ..._registeredDrivers,
      ...allChallans
          .where((c) => c.driverName.trim().isNotEmpty)
          .map(
            (c) => {
              'name': c.driverName,
              'vehicle': c.vehicleNo,
              'type': 'Assigned Fleet',
              'phone': c.contactNumber,
              'status': c.isDelivered ? 'Available' : 'On Transit',
            },
          ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.truck,
                        size: 16,
                        color: Color(0xFF166534),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Delivery Staff Performance & Fleet Assignments',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Add and manage internal drivers, vehicle assignments, and track live transit availability.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _showRegisterDriverDialog,
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text('Add Driver'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (drivers.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Column(
                children: [
                  Icon(
                    LucideIcons.truck,
                    size: 28,
                    color: Color(0xFF64748B),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'No Delivery Drivers Added Yet',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'You haven\'t added any drivers yet. Click below to register your business delivery driver to assign them to delivery challans and shipments.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            )
          else
            ...drivers.map(
              (d) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        LucideIcons.truck,
                        size: 17,
                        color: Color(0xFF166534),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d['name'] ?? '',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Vehicle: ${d['vehicle'] ?? '—'} • ${d['type'] ?? 'Delivery Van'}${(d['phone'] ?? '').isNotEmpty ? ' • ${d['phone']}' : ''}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        d['status'] ?? 'Available',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReverseLogisticsCard(
    List<DeliveryChallanModel> allChallans,
    List<SalesReturnModel> returns,
  ) {
    final failed = allChallans
        .where((c) => c.deliveryStatus.toLowerCase().contains('fail'))
        .toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(
                LucideIcons.refreshCw,
                size: 16,
                color: Color(0xFF475569),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Reverse Logistics (Return pick-ups & Failures)',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (failed.isEmpty && returns.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Column(
                children: [
                  Text(
                    'No Returns or Failed Deliveries',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'All shipments are on schedule with no return claims logged.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            )
          else
            ...returns.map(
              (r) => ListTile(
                dense: true,
                leading: const Icon(LucideIcons.refreshCw, size: 16),
                title: Text('${r.returnNumber} • ${r.customerName}'),
                subtitle: Text('Reason: ${r.reason}'),
                trailing: Text('₹${r.totalAmount.toStringAsFixed(0)}'),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showRegisterDriverDialog() async {
    final nameCtrl = TextEditingController();
    final regCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    var vehicleType = 'Delivery Van';
    var status = 'Available';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(
                          LucideIcons.truck,
                          size: 16,
                          color: Color(0xFF166534),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Register New Delivery Driver',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Add an internal business driver to your delivery fleet',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(LucideIcons.x, size: 17),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Driver Full Name *',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'e.g. Ramesh Kumar / Satish Yadav',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Vehicle Reg. No. *',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: regCtrl,
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'MH-12-QB-8821',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Vehicle Type',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: vehicleType,
                              isExpanded: true,
                              decoration: InputDecoration(
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Delivery Van',
                                  child: Text('Delivery Van'),
                                ),
                                DropdownMenuItem(
                                  value: 'Two-Wheeler',
                                  child: Text('Two-Wheeler'),
                                ),
                                DropdownMenuItem(
                                  value: 'Mini Truck',
                                  child: Text('Mini Truck'),
                                ),
                                DropdownMenuItem(
                                  value: 'Cargo Auto',
                                  child: Text('Cargo Auto'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => vehicleType = v);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Contact Mobile',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: phoneCtrl,
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: '+91 98234 56789',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Initial Status',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: status,
                              isExpanded: true,
                              decoration: InputDecoration(
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Available',
                                  child: Text('Available'),
                                ),
                                DropdownMenuItem(
                                  value: 'On Transit',
                                  child: Text('On Transit'),
                                ),
                                DropdownMenuItem(
                                  value: 'Offline',
                                  child: Text('Offline'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) setModalState(() => status = v);
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () {
                          final n = nameCtrl.text.trim();
                          final r = regCtrl.text.trim();
                          if (n.isEmpty || r.isEmpty) return;
                          setState(() {
                            _registeredDrivers.add({
                              'name': n,
                              'vehicle': r,
                              'type': vehicleType,
                              'phone': phoneCtrl.text.trim(),
                              'status': status,
                            });
                          });
                          Navigator.pop(ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF166534),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Register Driver'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: iconColor, size: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 2.5,
            color: iconColor.withValues(alpha: 0.75),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 4: E-INVOICE / IRN
  // ═══════════════════════════════════════════════════════════════
  Widget _buildEInvoiceTab(bool isMobile, SalesInvoiceState state) {
    final list = state.eInvoices;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Government Registered e-Invoices',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'IRN Authenticated GST compliant invoices',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => GenerateEInvoiceDialog.show(context),
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text('Generate e-Invoice'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            _buildEmptyStateCard(
              icon: LucideIcons.qrCode,
              title: 'No e-Invoices Found',
              message:
                  'Click "Generate e-Invoice" to authenticate an eligible invoice with an official IRN.',
            )
          else
            ...list.map(
              (rec) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    if (rec.qrCode.isNotEmpty) ...[
                      _renderQr(rec.qrCode),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${rec.invoiceNumber} • ${rec.customerName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            'IRN: ${rec.irn}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF4F46E5),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Ack: ${rec.ackNo} • Date: ${rec.ackDate} • Total: ${formatIndianCurrency(rec.totalAmount)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _renderQr(String rawQr) {
    final trimmed = rawQr.trim();
    if (trimmed.startsWith('data:image/') && trimmed.contains('base64,')) {
      try {
        final bytes = base64Decode(trimmed.split('base64,').last.trim());
        return Image.memory(bytes, width: 64, height: 64, fit: BoxFit.contain);
      } catch (_) {}
    }
    return QrImageView(
      data: trimmed,
      version: QrVersions.auto,
      size: 64,
      backgroundColor: Colors.white,
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 5: E-WAY BILL
  // ═══════════════════════════════════════════════════════════════
  Widget _buildEWayBillTab(bool isMobile, SalesInvoiceState state) {
    final list = state.allEWayBills;
    final useMobileCards =
        isMobile && !AppColors.isDesktopPlatform(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMobile)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Government e-Way Bills Transport tracking',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Official road/rail/air consignment e-Way Bills',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: () => GenerateEWayBillDialog.show(context),
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: const Text('Dispatch New Bill'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Government e-Way Bills Transport tracking',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Official road/rail/air consignment e-Way Bills',
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: () => GenerateEWayBillDialog.show(context),
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: const Text('Dispatch New Bill'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            _buildEmptyStateCard(
              icon: LucideIcons.fileText,
              title: 'No e-Way Bills Generated Yet',
              message:
                  'Click "Dispatch New Bill" to generate a valid e-Way Bill via POST /compliance/eway-bill/generate.',
            )
          else if (useMobileCards)
            ...list.map(
              (ewb) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'EWB #${ewb.ewayBillNo} • ${ewb.invoiceNumber}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${ewb.carrierName} • Vehicle: ${ewb.vehicleNo} • ${ewb.distanceKm.toStringAsFixed(0)} km • Valid upto: ${ewb.validUpto.isEmpty ? '—' : ewb.validUpto}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        ewb.status,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              clipBehavior: Clip.antiAlias,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final tableWidth = math.max(constraints.maxWidth, 860.0);
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: SizedBox(
                      width: tableWidth,
                      child: Table(
                        defaultVerticalAlignment:
                            TableCellVerticalAlignment.middle,
                        columnWidths: const {
                          0: FlexColumnWidth(1.6),
                          1: FlexColumnWidth(1.5),
                          2: FlexColumnWidth(2.1),
                          3: FlexColumnWidth(1.3),
                          4: FlexColumnWidth(1.5),
                          5: FixedColumnWidth(110),
                        },
                        children: [
                          TableRow(
                            decoration: const BoxDecoration(
                              color: Color(0xFFF8FAFC),
                              border: Border(
                                bottom: BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                            ),
                            children: [
                              _th('E-WAY BILL NO'),
                              _th('INVOICE REF'),
                              _th('CARRIER / TRANSPORTER'),
                              _th('VEHICLE NO'),
                              _th('DISTANCE / VALIDITY'),
                              _th('STATUS', alignRight: true),
                            ],
                          ),
                          ...list.map(
                            (ewb) => TableRow(
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Color(0xFFF1F5F9)),
                                ),
                              ),
                              children: [
                                _td(
                                  Text(
                                    ewb.ewayBillNo,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                      color: Color(0xFF1D4ED8),
                                    ),
                                  ),
                                ),
                                _td(
                                  Text(
                                    ewb.invoiceNumber,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                _td(
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        ewb.carrierName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      if (ewb.transporterId.isNotEmpty)
                                        Text(
                                          ewb.transporterId,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                _td(
                                  Text(
                                    ewb.vehicleNo.isEmpty ? '—' : ewb.vehicleNo,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                _td(
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${ewb.distanceKm.toStringAsFixed(0)} km • ${ewb.transportMode}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        ewb.validUpto.isEmpty
                                            ? 'Valid: —'
                                            : 'Valid: ${ewb.validUpto}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                _td(
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        ewb.status,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF166534),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // FILTER BAR & SHARED HELPERS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildFilterBar({
    required String hintText,
    required bool isMobile,
    required SalesInvoiceState state,
    Widget? leftExtraAction,
    Widget? trailingAction,
    List<String>? statusOptions,
  }) {
    final notifier = ref.read(salesInvoiceStateProvider.notifier);
    final statusChoices = statusOptions ??
        const [
          'All Status',
          'Paid',
          'Partial',
          'Pending',
          'POS Billed',
          'Overdue',
          'Draft',
        ];

    final searchField = SizedBox(
      height: 40,
      child: TextField(
        controller: _searchController,
        onChanged: notifier.setSearchQuery,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Icon(LucideIcons.search, size: 15),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(LucideIcons.x, size: 14),
                  onPressed: () {
                    _searchController.clear();
                    notifier.setSearchQuery('');
                  },
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
      ),
    );

    final dateBtn = OutlinedButton.icon(
      onPressed: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: state.filterDate ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (d != null) notifier.setFilterDate(d);
      },
      icon: const Icon(LucideIcons.calendar, size: 14),
      label: Text(
        state.filterDate != null
            ? formatDateDisplay(state.filterDate)
            : 'dd/mm/yyyy',
      ),
    );

    final statusDrop = Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: statusChoices.contains(state.statusFilter)
              ? state.statusFilter
              : 'All Status',
          items: statusChoices
              .map((s) => DropdownMenuItem(value: s, child: Text(s)))
              .toList(),
          onChanged: (v) {
            if (v != null) notifier.setStatusFilter(v);
          },
        ),
      ),
    );

    final resetBtn = IconButton(
      tooltip: 'Clear filters',
      icon: const Icon(LucideIcons.filter, size: 16),
      onPressed: () {
        _searchController.clear();
        notifier.clearFilters();
      },
    );

    if (!isMobile && trailingAction != null) {
      return Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          SizedBox(width: 280, child: searchField),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              ?leftExtraAction,
              dateBtn,
              statusDrop,
              resetBtn,
              trailingAction,
            ],
          ),
        ],
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: isMobile ? double.infinity : 320,
          child: searchField,
        ),
        ?leftExtraAction,
        dateBtn,
        statusDrop,
        resetBtn,
        ?trailingAction,
      ],
    );
  }

  Widget _th(String title, {bool alignRight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Text(
        title,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: Color(0xFF64748B),
        ),
      ),
    );
  }

  Widget _td(Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: child,
    );
  }

  Widget _buildErrorCard(String msg, {required VoidCallback onRetry}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        children: [
          const Icon(LucideIcons.circleAlert, color: Color(0xFFDC2626), size: 28),
          const SizedBox(height: 8),
          Text(
            msg,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF991B1B),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 14),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStateCard({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: const Color(0xFF94A3B8)),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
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
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(_StickyTabNavDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

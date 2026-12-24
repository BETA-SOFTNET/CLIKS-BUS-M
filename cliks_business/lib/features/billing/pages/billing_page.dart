import '../../subscription/models/subscription_limits.dart';
import '../../subscription/providers/subscription_provider.dart';
import '../../subscription/widgets/subscription_access_ui.dart';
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
import '../../../core/widgets/pagination_footer.dart';
import '../sales_invoice/models/sales_invoice_models.dart';
import '../sales_invoice/providers/sales_invoice_state_provider.dart';
import '../sales_invoice/services/sales_invoice_api_service.dart';
import '../sales_invoice/widgets/invoice_compliance_modals.dart';
import '../sales_invoice/widgets/invoice_payments_dialog.dart';
import '../sales_invoice/widgets/invoice_print_share_dialog.dart';
import 'orders_page.dart';

class BillingPage extends ConsumerStatefulWidget {
  const BillingPage({super.key, this.showOrdersInitially = false});

  final bool showOrdersInitially;

  @override
  ConsumerState<BillingPage> createState() => _BillingPageState();
}

enum _BillingTab {
  invoices('Sales Invoices', LucideIcons.receipt, Color(0xFFD97706), BusinessTier.starter),
  orders('Sales Orders', LucideIcons.shoppingCart, Color(0xFF1D4ED8), BusinessTier.micro),
  returns('Sales Returns (Customers)', LucideIcons.rotateCcw, Color(0xFFBE185D), BusinessTier.micro),
  warranty('Warranty & Replacement Claims', LucideIcons.shieldCheck, Color(0xFF059669), BusinessTier.micro),
  delivery('DELIVERY CHALLAN', LucideIcons.truck, Color(0xFF0284C7), BusinessTier.micro),
  eInvoice('e-Invoice', LucideIcons.qrCode, Color(0xFF4F46E5), BusinessTier.standard),
  eWayBill('e-Way Bill', LucideIcons.fileText, Color(0xFF0D9488), BusinessTier.standard);

  const _BillingTab(this.title, this.icon, this.color, this.minimum);

  final String title;
  final IconData icon;
  final Color color;
  final BusinessTier minimum;

  bool get isReturn => this == returns || this == warranty;
}

class _BillingPageState extends ConsumerState<BillingPage> {
  late _BillingTab _activeMainTab =
      widget.showOrdersInitially ? _BillingTab.orders : _BillingTab.invoices;

  // Delivery Challan Sub-Tabs: 0: Shipments & Real-Time Status, 1: Delivery Challans,
  // 2: Driver Performance, 3: Reverse Logistics
  int _activeDeliverySubTab = 0;
  String _challanSearchQuery = '';
  String _challanStatusFilter = 'All Statuses';

  final TextEditingController _searchController = TextEditingController();
  int _invoicesPage = 0;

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

  Future<void> _onSelectMainTab(_BillingTab tab) async {
    if (_activeMainTab == tab) return;
    try {
      await ref.read(subscriptionAccessProvider).requireTier(tab.minimum, tab.title);
    } on SubscriptionLimitException catch (error) {
      if (mounted) await showSubscriptionLimit(context, error);
      return;
    }
    if (!mounted) return;
    final notifier = ref.read(salesInvoiceStateProvider.notifier);
    notifier.setStatusFilter('All Status');
    setState(() => _activeMainTab = tab);
    if (tab.isReturn) {
      _loadReturnTab(tab);
    } else if (tab == _BillingTab.delivery) {
      notifier.loadDeliveryChallans();
    }
  }

  void _loadReturnTab(_BillingTab tab) {
    final notifier = ref.read(salesInvoiceStateProvider.notifier);
    final warranty = tab == _BillingTab.warranty;
    notifier.loadSalesReturns(kind: warranty ? SalesReturnKind.warranty : SalesReturnKind.sales);
    if (warranty) notifier.ensureCatalogsLoaded();
  }

  Future<void> _openComplianceDialog(
    BusinessQuota quota,
    Future<void> Function() open,
  ) async {
    try {
      await ref.read(salesInvoiceStateProvider.notifier).checkInvoiceQuota(quota);
      if (mounted) await open();
    } on SubscriptionLimitException catch (error) {
      if (mounted) await showSubscriptionLimit(context, error);
    } catch (_) {
      if (mounted) {
        await showSubscriptionLimit(context, const SubscriptionLimitException(
          'Could not check compliance usage. Try again.',
          showUpgrade: false,
        ));
      }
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
    ref.listen(navigationProvider, (previous, next) {
      if (!widget.showOrdersInitially &&
          previous?.currentRoute == AppRoute.billing &&
          next.currentRoute == AppRoute.billing &&
          _activeMainTab != _BillingTab.invoices) {
        setState(() => _activeMainTab = _BillingTab.invoices);
      }
    });
    ref.listen(
      salesInvoiceStateProvider.select((state) => (state.accountKey, state.branchId)),
      (_, _) {
        if (_activeMainTab.isReturn) {
          Future.microtask(() {
            if (mounted && _activeMainTab.isReturn) {
              _loadReturnTab(_activeMainTab);
            }
          });
        }
      },
    );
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
          floatingActionButton: (isMobile && _activeMainTab == _BillingTab.invoices)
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
    if (_activeMainTab == _BillingTab.invoices) return _buildInvoiceListTab(isMobile, state);
    return SubscriptionFeatureGate(
      minimum: _activeMainTab.minimum,
      builder: (_) => _buildPermittedTabBody(isMobile, state),
    );
  }

  Widget _buildPermittedTabBody(bool isMobile, SalesInvoiceState state) {
    return switch (_activeMainTab) {
      _BillingTab.invoices => _buildInvoiceListTab(isMobile, state),
      _BillingTab.orders => OrdersPage(
          embedded: true,
          onInvoiceConverted: () =>
              ref.read(salesInvoiceStateProvider.notifier).loadInvoices(force: true),
        ),
      _BillingTab.returns => _buildSalesReturnsTab(isMobile, state),
      _BillingTab.warranty => _buildSalesReturnsTab(isMobile, state, kind: SalesReturnKind.warranty),
      _BillingTab.delivery => _buildDeliveryChallanTab(isMobile, state),
      _BillingTab.eInvoice => _buildEInvoiceTab(isMobile, state),
      _BillingTab.eWayBill => _buildEWayBillTab(isMobile, state),
    };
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

  List<_BillingTab> _visibleTabs() {
    final limits = ref.watch(currentSubscriptionLimitsProvider).valueOrNull;
    return _BillingTab.values.where((tab) {
      if (tab == _BillingTab.eInvoice || tab == _BillingTab.eWayBill) {
        return limits != null && limits.tier.includes(tab.minimum);
      }
      return true;
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB NAVIGATION
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTabNav(bool isMobile) {
    final tabs = _visibleTabs();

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
            final isSelected = _activeMainTab == tabs[index];
            return Padding(
              padding: EdgeInsets.only(right: index == tabs.length - 1 ? 0 : 6),
              child: Builder(
                builder: (tabCtx) => GestureDetector(
                  onTap: () {
                    _onSelectMainTab(tabs[index]);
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
                          ? tabs[index].color
                          : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? tabs[index].color
                            : const Color(0xFFE5E7EB),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tabs[index].icon,
                          size: 14,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          tabs[index].title,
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
    final tabs = _visibleTabs();

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(tabs.length, (index) {
        final isSelected = _activeMainTab == tabs[index];
        final tabData = tabs[index];
        final activeColor = tabData.color;
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _onSelectMainTab(tabs[index]),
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
                  tabData.icon,
                  size: 14,
                  color:
                      isSelected ? Colors.white : const Color(0xFF475569),
                ),
                const SizedBox(width: 7),
                Text(
                  tabData.title,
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
  Widget _buildInvoiceListTab(bool isMobile, SalesInvoiceState state) {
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
            children: [
              ...paginateItems(filtered, _invoicesPage)
                  .map((inv) => _buildMobileInvoiceCard(inv, state)),
              PaginationFooter(
                totalItems: filtered.length,
                currentPage: _invoicesPage,
                itemLabel: 'invoices',
                onPageChanged: (p) => setState(() => _invoicesPage = p),
              ),
            ],
          )
        else
          Column(
            children: [
              _buildDesktopInvoicesTable(
                paginateItems(filtered, _invoicesPage),
                isMobile,
                state,
              ),
              PaginationFooter(
                totalItems: filtered.length,
                currentPage: _invoicesPage,
                itemLabel: 'invoices',
                onPageChanged: (p) => setState(() => _invoicesPage = p),
              ),
            ],
          ),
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
                  5: FixedColumnWidth(240),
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
                      _th('DATE / DUE'),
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
                              if (inv.billedBy.isNotEmpty) _buildBilledBy(inv.billedBy),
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
                        _td(_buildInvoiceDates(inv)),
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
                              if (ref
                                      .watch(currentSubscriptionLimitsProvider)
                                      .valueOrNull
                                      ?.tier
                                      .includes(BusinessTier.standard) ??
                                  false) ...[
                                const SizedBox(height: 4),
                                InkWell(
                                  onTap: (inv.hasEInvoice || isIrnBusy)
                                      ? null
                                      : () => _openComplianceDialog(
                                        BusinessQuota.eInvoices,
                                        () => GenerateEInvoiceDialog.show(
                                            context,
                                            initialInvoice: inv,
                                          ),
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
                                tooltip: 'Dispatch shipment',
                                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(LucideIcons.truck, size: 15),
                                onPressed: inv.isCancelled ? null : () => _dispatchInvoice(inv),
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
                    if (inv.billedBy.isNotEmpty) _buildBilledBy(inv.billedBy),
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
              Expanded(child: _buildInvoiceDates(inv)),
              const SizedBox(width: 8),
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
                tooltip: 'Dispatch shipment',
                icon: const Icon(LucideIcons.truck, size: 16),
                onPressed: inv.isCancelled ? null : () => _dispatchInvoice(inv),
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
  Widget _buildBilledBy(String name) => Text(
    'Billed by: $name',
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF047857)),
  );

  Widget _buildInvoiceDates(SalesInvoiceModel invoice) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(formatDateDisplay(invoice.invoiceDate, invoice.rawInvoiceDate),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      if (invoice.dueDate != null || invoice.rawDueDate.isNotEmpty)
        Text('Due: ${formatDateDisplay(invoice.dueDate, invoice.rawDueDate)}',
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
    ],
  );

  Future<void> _dispatchInvoice(SalesInvoiceModel invoice) async {
    try {
      await ref.read(subscriptionAccessProvider).requireTier(BusinessTier.micro, 'Delivery challans');
      if (!mounted) return;
      await DispatchChallanDialog.show(context, initialInvoice: invoice);
    } on SubscriptionLimitException catch (error) {
      if (mounted) await showSubscriptionLimit(context, error);
    }
  }

  Widget _invoiceStatusBadge(SalesInvoiceModel inv) {
    Color bg = const Color(0xFFFEF3C7);
    Color fg = const Color(0xFF92400E);
    if (inv.isPos && inv.isPaid) {
      bg = const Color(0xFFEEF2FF);
      fg = const Color(0xFF3730A3);
    } else if (inv.isPaid) {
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
        inv.isPos && inv.isPaid ? 'POS BILLED PRODUCT' : inv.displayStatus.toUpperCase(),
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: SALES RETURNS (CUSTOMERS)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildSalesReturnsTab(
    bool isMobile,
    SalesInvoiceState state, {
    SalesReturnKind kind = SalesReturnKind.sales,
  }) {
    final warranty = kind == SalesReturnKind.warranty;
    final records = warranty ? state.warrantyClaims : state.salesReturns;
    final returns = warranty ? state.filteredWarrantyClaims : state.filteredReturns;
    final loading = warranty ? state.isLoadingWarrantyClaims : state.isLoadingReturns;
    final error = warranty ? state.warrantyClaimsError : state.returnsError;
    final statuses = records.map((record) => record.status.trim()).where((status) => status.isNotEmpty).toSet().toList()..sort();
    void refresh() => ref.read(salesInvoiceStateProvider.notifier)
        .loadSalesReturns(force: true, kind: kind);
    final useMobileCards =
        isMobile && !AppColors.isDesktopPlatform(context);

    final createReturnBtn = ElevatedButton.icon(
      onPressed: () => CreateSalesReturnDialog.show(context, kind: kind),
      icon: const Icon(LucideIcons.plus, size: 14),
      label: Text(
        warranty ? 'Log Warranty Claim' : 'Create Sales Return',
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: warranty ? const Color(0xFF047857) : const Color(0xFFE11D48),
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
              hintText: warranty ? 'Search claims, products or serials…' : 'Search client or invoice #...',
              isMobile: isMobile,
              state: state,
              statusOptions: ['All Status', ...statuses],
              leftExtraAction: IconButton(
                tooltip: warranty ? 'Refresh warranty claims' : 'Refresh sales returns',
                onPressed: loading ? null : refresh,
                icon: const Icon(LucideIcons.refreshCw, size: 15),
              ),
              trailingAction: createReturnBtn,
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          if (loading && records.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: _buildErrorCard(
                error,
                onRetry: refresh,
              ),
            ),
          if (!loading && error == null && returns.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: _buildEmptyStateCard(
                icon: warranty ? LucideIcons.shieldCheck : LucideIcons.rotateCcw,
                title: records.isNotEmpty ? 'No matching records'
                    : warranty ? 'No Warranty Claims Recorded' : 'No Sales Returns Recorded',
                message: records.isNotEmpty ? 'Clear filters to see all records.'
                    : warranty ? 'Log a warranty claim for a product on a sales invoice.'
                    : 'Create a customer sales return to issue a credit note.',
              ),
            )
          else if (returns.isNotEmpty && useMobileCards)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: returns
                    .map((ret) => _buildMobileSalesReturnCard(ret, warrantyPeriod: _claimPeriod(ret, state)))
                    .toList(),
              ),
            )
          else if (returns.isNotEmpty)
            if (warranty)
              _buildWarrantyClaimsTable(returns, state)
            else
              _buildDesktopSalesReturnsTable(returns),
        ],
      ),
    );
  }

  String _formatSlashDate(String raw) {
    final parsed = DateTime.tryParse(raw.trim())?.toLocal();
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
            upper.isEmpty ? '—' : upper,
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

  Widget _buildMobileSalesReturnCard(SalesReturnModel ret, {required String warrantyPeriod}) {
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
          if (ret.isWarranty) ...[
            const SizedBox(height: 4),
            Text(ret.productName.isEmpty ? '—' : ret.productName),
            if (ret.serialNumber.isNotEmpty) Text('Serial / IMEI  ${ret.serialNumber}'),
            if (warrantyPeriod.isNotEmpty) Text('Warranty period  $warrantyPeriod'),
            if (ret.claimLabel.isNotEmpty) Text(ret.claimLabel),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: _buildReturnStatusStack(ret)),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => SalesReturnDetailsDialog.show(context, ret, warrantyPeriod: warrantyPeriod),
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
  // TAB 2: WARRANTY & REPLACEMENT CLAIMS
  String _claimPeriod(SalesReturnModel claim, SalesInvoiceState state) {
    if (!claim.isWarranty || claim.warrantyPeriod.isNotEmpty) return claim.warrantyPeriod;
    final selected = claim.items.map((item) => item.productId).toSet();
    return state.products.where((product) => selected.contains(product.id))
        .map((product) => product.warrantyPeriod)
        .where((period) => period.isNotEmpty).toSet().join(', ');
  }

  Widget _buildWarrantyClaimsTable(List<SalesReturnModel> claims, SalesInvoiceState state) {
    DataCell textCell(String value) => DataCell(Text(value.isEmpty ? '—' : value));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('CLAIM REF #')),
          DataColumn(label: Text('PRODUCT / ITEM')),
          DataColumn(label: Text('CUSTOMER / SUPPLIER')),
          DataColumn(label: Text('SERIAL / IMEI')),
          DataColumn(label: Text('CLAIM TYPE')),
          DataColumn(label: Text('STATUS')),
          DataColumn(label: Text('PERIOD')),
          DataColumn(label: Text('ACTIONS')),
        ],
        rows: [
          for (final claim in claims)
            DataRow(cells: [
              textCell(claim.returnNumber),
              textCell(claim.productName),
              textCell(claim.customerName),
              textCell(claim.serialNumber),
              textCell(claim.claimLabel),
              DataCell(_buildReturnStatusStack(claim)),
              textCell(_claimPeriod(claim, state)),
              DataCell(OutlinedButton(
                onPressed: () => SalesReturnDetailsDialog.show(context, claim,
                    warrantyPeriod: _claimPeriod(claim, state)),
                child: const Text('View Details'),
              )),
            ]),
        ],
      ),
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
          if (isMobile) ...[
            Row(
              children: [
                Expanded(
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
                const SizedBox(width: 8),
                _buildCompactFilterIconBtn(
                  activeCount: _challanStatusFilter != 'All Statuses' ? 1 : 0,
                  onTap: () => _showChallanStatusFilterSheet(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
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
            ),
          ] else ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 300,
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
          ],
          const SizedBox(height: 16),
        ],
        if (_activeDeliverySubTab == 2)
          _buildDriverPerformanceCard()
        else if (state.isLoadingChallans && allChallans.isEmpty)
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
                    Expanded(
                      child: Text(
                        'Generated Delivery Challans (Product Dispatches)',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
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
        else
          _buildReverseLogisticsCard(allChallans, state.salesReturns),
      ],
    );
  }

  Widget _buildDriverPerformanceCard() {
    final scope = ref.watch(currentSubscriptionScopeProvider);
    final provider = deliveryDriversProvider(scope);
    final result = ref.watch(provider);
    final drivers = result.valueOrNull ?? const <DeliveryDriver>[];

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
                      Flexible(
                        child: Text(
                          'Delivery Staff Performance & Fleet Assignments',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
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
          if (result.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (result.hasError)
            _buildErrorCard(
              result.error is SalesInvoiceApiException
                  ? (result.error! as SalesInvoiceApiException).message
                  : 'Could not load delivery drivers.',
              onRetry: () => ref.invalidate(provider),
            )
          else if (drivers.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Column(
                children: [
                  Icon(LucideIcons.truck, size: 28, color: Color(0xFF64748B)),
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
                            d.name.isEmpty ? '—' : d.name,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            [
                              'Vehicle: ${d.vehicleNumber.isEmpty ? '—' : d.vehicleNumber}',
                              if (d.vehicleType.isNotEmpty) d.vehicleType,
                              if (d.mobile.isNotEmpty && d.mobile != 'N/A')
                                d.mobile,
                            ].join(' • '),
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
                        d.status.isEmpty ? '—' : d.status,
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
    final scope = ref.read(currentSubscriptionScopeProvider);
    final repository = ref.read(salesInvoiceRepositoryProvider);
    var name = '';
    var registration = '';
    var mobile = '';
    var saving = false;
    String? error;
    var vehicleType = 'Delivery Van';
    var status = 'Available';

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => PopScope(
          canPop: !saving,
          child: Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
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
                          onPressed: saving ? null : () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Driver Full Name *',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      enabled: !saving,
                      onChanged: (value) => name = value,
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
                                enabled: !saving,
                                onChanged: (value) => registration = value,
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
                                onChanged: saving
                                    ? null
                                    : (v) {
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
                                enabled: !saving,
                                onChanged: (value) => mobile = value,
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
                                    value: 'On Delivery',
                                    child: Text('On Transit'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Off Duty',
                                    child: Text('Offline'),
                                  ),
                                ],
                                onChanged: saving
                                    ? null
                                    : (v) {
                                        if (v != null) {
                                          setModalState(() => status = v);
                                        }
                                      },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(ctx).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: saving ? null : () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (saving) return;
                                  if (name.trim().isEmpty ||
                                      registration.trim().isEmpty) {
                                    setModalState(
                                      () => error = 'Enter the driver name and vehicle registration number.',
                                    );
                                    return;
                                  }
                                  if (!mounted ||
                                      scope !=
                                          ref.read(
                                            currentSubscriptionScopeProvider,
                                          )) {
                                    setModalState(
                                      () => error = 'The account or branch changed. Reopen this form.',
                                    );
                                    return;
                                  }
                                  setModalState(() {
                                    saving = true;
                                    error = null;
                                  });
                                  try {
                                    await repository.registerDeliveryDriver(
                                      DeliveryDriver(
                                        name: name.trim(),
                                        vehicleNumber: registration.trim(),
                                        vehicleType: vehicleType,
                                        mobile: mobile.trim(),
                                        status: status,
                                      ),
                                      accountEmail: scope.$1,
                                      branchId: scope.$2,
                                    );
                                    if (mounted &&
                                        scope ==
                                            ref.read(
                                              currentSubscriptionScopeProvider,
                                            )) {
                                      ref.invalidate(
                                        deliveryDriversProvider(scope),
                                      );
                                      _showMessage('Driver registered.');
                                    }
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  } catch (failure) {
                                    if (!ctx.mounted) return;
                                    setModalState(() {
                                      saving = false;
                                      error =
                                          failure is SalesInvoiceApiException
                                          ? failure.message
                                          : 'Could not register the driver.';
                                    });
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF166534),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            saving ? 'Registering…' : 'Register Driver',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
                onPressed: () => _openComplianceDialog(
                  BusinessQuota.eInvoices, () => GenerateEInvoiceDialog.show(context),
                ),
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
                  onPressed: () => _openComplianceDialog(
                    BusinessQuota.eWayBills, () => GenerateEWayBillDialog.show(context),
                  ),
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
                  onPressed: () => _openComplianceDialog(
                    BusinessQuota.eWayBills, () => GenerateEWayBillDialog.show(context),
                  ),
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
  Widget _buildCompactFilterIconBtn({
    required int activeCount,
    required VoidCallback onTap,
  }) {
    final hasFilters = activeCount > 0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: hasFilters ? const Color(0xFFECFDF5) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                hasFilters ? const Color(0xFF047857) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.slidersHorizontal,
              size: 16,
              color: hasFilters
                  ? const Color(0xFF047857)
                  : const Color(0xFF334155),
            ),
            if (hasFilters) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFF047857),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$activeCount',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showChallanStatusFilterSheet() async {
    const options = ['All Statuses', 'Packed', 'Dispatched', 'Delivered'];
    String current = _challanStatusFilter;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.slidersHorizontal,
                          size: 18,
                          color: Color(0xFF047857),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Filter Shipments',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (current != 'All Statuses')
                          TextButton(
                            onPressed: () {
                              setSheetState(() => current = 'All Statuses');
                              setState(
                                  () => _challanStatusFilter = 'All Statuses');
                            },
                            child: const Text('Clear'),
                          ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    const Text(
                      'STATUS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: options.map((s) {
                        final isSelected = s == current;
                        return ChoiceChip(
                          label: Text(s),
                          selected: isSelected,
                          selectedColor: const Color(0xFFECFDF5),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? const Color(0xFF047857)
                                : const Color(0xFF334155),
                          ),
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFF047857)
                                : const Color(0xFFE2E8F0),
                          ),
                          onSelected: (_) {
                            setSheetState(() => current = s);
                            setState(() => _challanStatusFilter = s);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF047857),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Done'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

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

    if (isMobile) {
      final activeStatus = statusChoices.contains(state.statusFilter)
          ? state.statusFilter
          : 'All Status';
      final activeFilterCount = (state.filterDate != null ? 1 : 0) +
          (activeStatus != 'All Status' ? 1 : 0);
      final hasFilters = activeFilterCount > 0;

      final filterSheetBtn = InkWell(
        onTap: () => _showMobileFilterSheet(
          state: state,
          statusChoices: statusChoices,
        ),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: hasFilters ? const Color(0xFFECFDF5) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasFilters
                  ? const Color(0xFF047857)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.slidersHorizontal,
                size: 16,
                color: hasFilters
                    ? const Color(0xFF047857)
                    : const Color(0xFF334155),
              ),
              if (hasFilters) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFF047857),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$activeFilterCount',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 8),
              filterSheetBtn,
            ],
          ),
          if (trailingAction != null || leftExtraAction != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (trailingAction != null) Expanded(child: trailingAction),
                if (trailingAction != null && leftExtraAction != null)
                  const SizedBox(width: 8),
                ?leftExtraAction,
              ],
            ),
          ],
        ],
      );
    }

    if (trailingAction != null) {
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
          width: 320,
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

  Future<void> _showMobileFilterSheet({
    required SalesInvoiceState state,
    required List<String> statusChoices,
  }) async {
    final notifier = ref.read(salesInvoiceStateProvider.notifier);
    DateTime? selectedDate = state.filterDate;
    String selectedStatus = statusChoices.contains(state.statusFilter)
        ? state.statusFilter
        : 'All Status';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final hasAny =
                selectedDate != null || selectedStatus != 'All Status';
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.slidersHorizontal,
                          size: 18,
                          color: Color(0xFF047857),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Filters',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (hasAny)
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                selectedDate = null;
                                selectedStatus = 'All Status';
                              });
                              notifier.setFilterDate(null);
                              notifier.setStatusFilter('All Status');
                            },
                            child: const Text('Clear All'),
                          ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    const Text(
                      'DATE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final d = await showDatePicker(
                                context: ctx,
                                initialDate: selectedDate ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2100),
                              );
                              if (d != null) {
                                setSheetState(() => selectedDate = d);
                                notifier.setFilterDate(d);
                              }
                            },
                            icon: const Icon(LucideIcons.calendar, size: 15),
                            label: Text(
                              selectedDate != null
                                  ? formatDateDisplay(selectedDate)
                                  : 'dd/mm/yyyy',
                            ),
                          ),
                        ),
                        if (selectedDate != null) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Clear date',
                            onPressed: () {
                              setSheetState(() => selectedDate = null);
                              notifier.setFilterDate(null);
                            },
                            icon: const Icon(LucideIcons.x, size: 16),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'STATUS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: statusChoices.map((s) {
                        final isSelected = s == selectedStatus;
                        return ChoiceChip(
                          label: Text(s),
                          selected: isSelected,
                          selectedColor: const Color(0xFFECFDF5),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? const Color(0xFF047857)
                                : const Color(0xFF334155),
                          ),
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFF047857)
                                : const Color(0xFFE2E8F0),
                          ),
                          onSelected: (_) {
                            setSheetState(() => selectedStatus = s);
                            notifier.setStatusFilter(s);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF047857),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Done'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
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

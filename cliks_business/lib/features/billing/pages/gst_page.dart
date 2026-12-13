import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../gst/models/gst_models.dart';
import '../gst/providers/gst_state_provider.dart';

// ─── DATA MODELS ──────────────────────────────────────────────

class Gstr1InvoiceItem {
  final String invNo;
  final String date;
  final String customer;
  final String gstin;
  final String type;
  final String pos;
  double taxableValue;
  String cgstSgst;
  String igst;
  double totalGst;
  String status;
  String irnStatus;

  Gstr1InvoiceItem({
    required this.invNo,
    required this.date,
    required this.customer,
    required this.gstin,
    required this.type,
    required this.pos,
    required this.taxableValue,
    this.cgstSgst = '—',
    this.igst = '—',
    required this.totalGst,
    this.status = 'READY',
    this.irnStatus = 'IRN Generated',
  });
}

class VendorInvoiceItem {
  String gstin;
  String vendor;
  final String invNo;
  final String date;
  double totalVal;
  double gstAmt;
  String split;
  double eligibleItc;
  String status;

  VendorInvoiceItem({
    required this.gstin,
    required this.vendor,
    required this.invNo,
    required this.date,
    required this.totalVal,
    required this.gstAmt,
    required this.split,
    required this.eligibleItc,
    this.status = 'PENDING',
  });
}

class _GstTabConfig {
  final String label;
  final IconData icon;
  final Color activeColor;

  _GstTabConfig({
    required this.label,
    required this.icon,
    required this.activeColor,
  });
}

// ─── INDIAN CURRENCY FORMATTER ────────────────────────────────

String _formatCurrency(double amount) {
  if (amount == 0) return '₹0';
  final isNeg = amount < 0;
  final absAmt = amount.abs();
  final integerPart = absAmt.toInt().toString();

  // If there's a decimal component
  final decimalPart = (absAmt - absAmt.toInt()).toStringAsFixed(2).substring(1);
  final hasDecimals = decimalPart != '.00';

  String formattedInt;
  if (integerPart.length <= 3) {
    formattedInt = integerPart;
  } else {
    final last3 = integerPart.substring(integerPart.length - 3);
    final remaining = integerPart.substring(0, integerPart.length - 3);
    final buffer = StringBuffer();
    for (int i = 0; i < remaining.length; i++) {
      if (i > 0 && (remaining.length - i) % 2 == 0) {
        buffer.write(',');
      }
      buffer.write(remaining[i]);
    }
    formattedInt = '${buffer.toString()},$last3';
  }

  return '${isNeg ? '-' : ''}₹$formattedInt${hasDecimals ? decimalPart : ''}';
}

// ─── MAIN GST PAGE ────────────────────────────────────────────

class GstPage extends ConsumerStatefulWidget {
  const GstPage({super.key});

  @override
  ConsumerState<GstPage> createState() => _GstPageState();
}

class _GstPageState extends ConsumerState<GstPage> {
  // 0: GSTR-1 (Sales) - (Magenta #BE185D)
  // 1: GSTR-2 (Purchase) - (Royal Blue #2563EB)
  // 2: GSTR-3B (Liability) - Image 1 & 2 (Solid Purple #7C3AED)
  // 3: GSTR-9 (Annual) - Image 3 & 4 (Solid Amber #D97706)
  int _activeTab = 2; // Default to Tab 2: GSTR-3B (Liability) as in reference screenshots

  final TextEditingController _searchCtrl = TextEditingController();

  String _selectedGstr9Fy = '2025-26';

  List<Gstr1InvoiceItem> get _gstr1Invoices {
    final items = ref.read(gstStateProvider).activeSalesInvoices;
    return items
        .map(
          (i) => Gstr1InvoiceItem(
            invNo: i.invoiceNumber,
            date: i.invoiceDate,
            customer: i.customerName,
            gstin: i.customerGstin,
            type: i.invoiceType,
            pos: i.placeOfSupply,
            taxableValue: i.taxableValue,
            cgstSgst: (i.cgst > 0 || i.sgst > 0)
                ? 'C: ${_formatCurrency(i.cgst)} / S: ${_formatCurrency(i.sgst)}'
                : '—',
            igst: i.igst > 0 ? _formatCurrency(i.igst) : '—',
            totalGst: i.totalGst,
            status: i.status,
            irnStatus: i.irnStatus,
          ),
        )
        .toList();
  }

  List<VendorInvoiceItem> get _vendorInvoices {
    final items = ref.read(gstStateProvider).reconciliations.data;
    return items
        .map(
          (r) => VendorInvoiceItem(
            gstin: r.vendorGstin,
            vendor: r.vendorName,
            invNo: r.invoiceNumber,
            date: r.invoiceDate,
            totalVal: r.invoiceAmount,
            gstAmt: r.totalGst,
            split: r.igst > 0
                ? 'IGST: ${_formatCurrency(r.igst)}'
                : 'C: ${_formatCurrency(r.cgst)} / S: ${_formatCurrency(r.sgst)}',
            eligibleItc: r.eligibleItc,
            status: r.status,
          ),
        )
        .toList();
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(gstStateProvider.notifier)
          .initializeIfNeeded(activeTabIndex: _activeTab);
    });
  }

  void _selectTab(int index) {
    if (_activeTab != index) {
      setState(() => _activeTab = index);
    }
    ref.read(gstStateProvider.notifier).loadTabIfNeeded(index);
  }

  Widget _buildGstInlineState({
    required bool isLoading,
    required String? error,
    required bool hasData,
    required VoidCallback onRetry,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    if (isLoading && !hasData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              SizedBox(height: 12),
              Text(
                'Loading GST compliance data...',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      );
    }

    if (error != null && !hasData) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                LucideIcons.alertCircle,
                size: 30,
                color: Color(0xFFDC2626),
              ),
              const SizedBox(height: 10),
              Text(
                error,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(LucideIcons.refreshCw, size: 14),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.inbox,
              size: 28,
              color: Color(0xFF94A3B8),
            ),
            const SizedBox(height: 10),
            Text(
              emptyTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              emptySubtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  void _showGstSnackBar(String message, {bool isError = false, Color? color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            color ?? (isError ? const Color(0xFFDC2626) : const Color(0xFF166534)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  GstInvoiceModel? _findGstInvoiceModel(String invNo) {
    for (final inv in ref.read(gstStateProvider).invoices.data) {
      if (inv.invoiceNumber == invNo) return inv;
    }
    return null;
  }

  Future<void> _handleDeleteGstr1Invoice(Gstr1InvoiceItem inv) async {
    final model = _findGstInvoiceModel(inv.invNo);
    if (model == null || model.id.isEmpty) {
      _showGstSnackBar(
        'Only GST invoices created in /gst/invoices can be deleted here.',
        isError: true,
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Delete GST Invoice',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text('Delete GST invoice "${inv.invNo}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(gstStateProvider.notifier).deleteGstInvoice(model.id);
      _showGstSnackBar('GST invoice "${inv.invNo}" deleted.');
    } catch (e) {
      _showGstSnackBar(e.toString(), isError: true);
    }
  }

  Future<void> _handleRunReconciliation() async {
    try {
      await ref.read(gstStateProvider.notifier).runReconciliation();
      _showGstSnackBar(
        'GST reconciliation completed and refreshed.',
        color: const Color(0xFF2563EB),
      );
    } catch (e) {
      _showGstSnackBar(e.toString(), isError: true);
    }
  }

  void _openGenerateGstInvoiceDialog() {
    ref.read(gstStateProvider.notifier).ensureInvoiceFormDependencies();
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _GenerateGstInvoiceDialog(
        onSubmit: (payload) async {
          final created = await ref
              .read(gstStateProvider.notifier)
              .createGstInvoice(payload);
          if (!mounted) return;
          _selectTab(0);
          _showGstSnackBar(
            'GST Invoice "${created.invoiceNumber}" generated.',
          );
        },
      ),
    );
  }

  void _openEwayBillDialog() {
    ref.read(gstStateProvider.notifier).loadTabIfNeeded(0);
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _EwayBillManagementDialog(
        onGenerate: (payload) async {
          final created = await ref
              .read(gstStateProvider.notifier)
              .generateEwayBill(payload);
          if (!mounted) return;
          _showGstSnackBar(
            'E-Way Bill "${created.ewayBillNumber}" generated (internal record).',
            color: const Color(0xFF2563EB),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Gstr1InvoiceItem> get _filteredGstr1 {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _gstr1Invoices;
    return _gstr1Invoices.where((i) {
      return i.invNo.toLowerCase().contains(q) ||
          i.customer.toLowerCase().contains(q) ||
          i.gstin.toLowerCase().contains(q) ||
          i.pos.toLowerCase().contains(q) ||
          i.type.toLowerCase().contains(q);
    }).toList();
  }

  // ─── ACTION MODALS ──────────────────────────────────────────

  void _openVerifyVendorInvoiceModal({VendorInvoiceItem? initialItem}) {
    _handleRunReconciliation();
  }

  void _openQrCodeModal(Gstr1InvoiceItem item) {
    final model = _findGstInvoiceModel(item.invNo);
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _InvoiceQrCodeDialog(
        item: item,
        hasBackendQr: model?.qrCodeData != null && model!.qrCodeData!.isNotEmpty,
      ),
    );
  }

  void _downloadGstr3bReport() {
    final gstr3b = ref.read(gstStateProvider).gstr3b.data;
    _showGstSnackBar(
      'Generated local GSTR-3B summary (${_formatCurrency(gstr3b.totalOutputLiability)} output, ${_formatCurrency(gstr3b.itcAvailable)} ITC). Not a portal filing.',
      color: const Color(0xFF6D28D9),
    );
  }

  void _exportGstr9Pdf() {
    final gstr9 = ref.read(gstStateProvider).gstr9.data;
    if (!gstr9.hasData) {
      _showGstSnackBar(
        'No annual GST data available for FY ${gstr9.financialYear} to export.',
        isError: true,
      );
      return;
    }
    _showGstSnackBar(
      'Exported local GSTR-9 summary for FY ${gstr9.financialYear} (application-generated report).',
      color: const Color(0xFF0F172A),
    );
  }

  // ─── BUILD ROOT ──────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.watch(gstStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;
    final isDesktop = !isMobile || screenWidth >= 768 || Theme.of(context).platform == TargetPlatform.macOS;

    if (isDesktop) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isMobile ? 12 : 24,
            isMobile ? 12 : 20,
            isMobile ? 12 : 24,
            isMobile ? 80 : 40,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── 1. TOP HEADER (Image 1, 2, 3, 4) ───
              _buildTopHeader(isMobile),
              const SizedBox(height: 18),

              // ─── 2. GOVERNMENT GSTIN REGISTERED CARD (Image 1, 2, 3, 4) ───
              _buildGstinBanner(isMobile),
              const SizedBox(height: 18),

              // ─── 3. STAT METRIC CARDS (Image 1 & 2 vs Image 3 & 4) ───
              _buildMetricStatCards(isMobile),
              const SizedBox(height: 20),

              // ─── 4. FOUR TAB NAVIGATION PILLS (Image 1, 2, 3, 4) ───
              _buildTabBar(isMobile),
              const SizedBox(height: 18),

              // ─── 5. ACTIVE TAB CONTENT ───
              if (_activeTab == 0) _buildGstr1Content(isMobile),
              if (_activeTab == 1) _buildGstr2Content(isMobile),
              if (_activeTab == 2) _buildGstr3bContent(isMobile),
              if (_activeTab == 3) _buildGstr9Content(isMobile),
            ],
          ),
        ),
      );
    }

    // ─── MOBILE OS REDESIGN (Android & iOS) ───
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      floatingActionButton: _activeTab == 2
          ? FloatingActionButton.extended(
              heroTag: 'mobile_gst_summary_fab',
              onPressed: _downloadGstr3bReport,
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(LucideIcons.download, size: 16),
              label: const Text(
                'Download Summary',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.1,
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: _buildMobileHeroSummary(),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTabNavDelegate(
                child: Container(
                  color: const Color(0xFFF8FAFC),
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: _buildMobileTabNav(),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildGstinBanner(true),
                    const SizedBox(height: 14),
                    Builder(
                      builder: (context) {
                        if (_activeTab == 0) return _buildGstr1Content(true);
                        if (_activeTab == 1) return _buildGstr2Content(true);
                        if (_activeTab == 2) return _buildGstr3bContent(true);
                        if (_activeTab == 3) return _buildGstr9Content(true);
                        return const SizedBox.shrink();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileHeroSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.heroGradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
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
          // Top Row: Section Category + Live Sync Pill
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
                        LucideIcons.percent,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'GST RETURNS & COMPLIANCE',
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
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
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
                      'PORTAL SYNCED',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: Colors.greenAccent.shade100,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final gstState = ref.read(gstStateProvider);
              final gstinText = gstState.effectiveGstin.isNotEmpty
                  ? gstState.effectiveGstin
                  : 'Not Configured';
              final gstr3b = gstState.gstr3b.data;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildHeroKpiChip(
                      'GSTIN',
                      gstinText,
                      LucideIcons.award,
                    ),
                    const SizedBox(width: 6),
                    _buildHeroKpiChip(
                      'Output Tax',
                      _formatCurrency(gstr3b.totalOutputLiability),
                      LucideIcons.arrowUpRight,
                    ),
                    const SizedBox(width: 6),
                    _buildHeroKpiChip(
                      'Input Tax (ITC)',
                      _formatCurrency(gstr3b.itcAvailable),
                      LucideIcons.arrowDownLeft,
                    ),
                    const SizedBox(width: 6),
                    _buildHeroKpiChip(
                      'Net Payable',
                      _formatCurrency(gstr3b.computedNetLiability),
                      LucideIcons.percent,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeroKpiChip(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10.5, color: Colors.white),
          const SizedBox(width: 5),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMobileTabNav() {
    final tabs = [
      const _GstTabNavData('GSTR-1 (Sales)', LucideIcons.fileText),
      const _GstTabNavData('GSTR-2 (Purchase)', LucideIcons.refreshCw),
      const _GstTabNavData('GSTR-3B (Liability)', LucideIcons.percent),
      const _GstTabNavData('GSTR-9 (Annual)', LucideIcons.award),
    ];

    return Container(
      color: const Color(0xFFF8FAFC),
      height: 38,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: Row(
          children: List.generate(tabs.length, (index) {
            final isSelected = _activeTab == index;
            final isLast = index == tabs.length - 1;
            return Padding(
              padding: EdgeInsets.only(right: isLast ? 0 : 6),
              child: Builder(
                builder: (tabContext) {
                  return GestureDetector(
                    onTap: () {
                      _selectTab(index);
                      Scrollable.ensureVisible(
                        tabContext,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        alignment: 0.5,
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF166534) : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF166534)
                              : const Color(0xFFE5E7EB),
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF166534).withValues(alpha: 0.2),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1.5),
                                ),
                              ]
                            : [],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            tabs[index].icon,
                            size: 11.5,
                            color: isSelected ? Colors.white : const Color(0xFF6B7280),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            tabs[index].label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                              color: isSelected ? Colors.white : const Color(0xFF374151),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          }),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 1. TOP HEADER (Image 1, 2, 3, 4)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTopHeader(bool isMobile) {
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: _openEwayBillDialog,
          icon: Icon(LucideIcons.truck, size: isMobile ? 13 : 14),
          label: Text(
            'E-Way Bills',
            style: TextStyle(fontSize: isMobile ? 11.5 : 12.5, fontWeight: FontWeight.w700),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF0F172A),
            side: const BorderSide(color: Color(0xFFCBD5E1)),
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 14, vertical: isMobile ? 8 : 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        ElevatedButton.icon(
          onPressed: _openGenerateGstInvoiceDialog,
          icon: Icon(LucideIcons.plus, size: isMobile ? 13 : 14),
          label: Text(
            'Generate GST Invoice',
            style: TextStyle(fontSize: isMobile ? 11.5 : 12.5, fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFE11D48),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 14, vertical: isMobile ? 8 : 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(LucideIcons.percent, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GST & Tax Compliance',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      'Prepare returns, authenticate tax records, and reconcile purchase ITC.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          actions,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFE11D48),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            LucideIcons.percent,
            color: Colors.white,
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GST & Tax Compliance',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Prepare returns, authenticate tax records, and reconcile purchase ITC.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        actions,
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 2. GOVERNMENT GSTIN REGISTERED CARD (Image 1, 2, 3, 4)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildGstinBanner(bool isMobile) {
    final gstState = ref.read(gstStateProvider);
    final gstin = gstState.effectiveGstin;
    final hasGstin = gstin.isNotEmpty;
    final isVerified = gstState.settings.data.isVerified;
    final businessName = gstState.effectiveBusinessName;
    final businessType = gstState.settings.data.businessType;
    final stateCode = gstState.effectiveStateCode;
    final stateName = gstState.effectiveStateName;

    final statusTitle = !hasGstin
        ? 'GSTIN Not Configured'
        : (isVerified ? 'GSTIN Verified' : 'GSTIN Configured (Unverified)');
    final subtitleParts = <String>[
      if (businessName.isNotEmpty) 'Legal Name: $businessName',
      if (businessType.isNotEmpty) 'Type: $businessType',
      if (gstState.profile.data.address.isNotEmpty) gstState.profile.data.address,
    ];
    final subtitleText = subtitleParts.isNotEmpty
        ? subtitleParts.join(' | ')
        : (hasGstin
            ? 'GST settings synced from business profile'
            : 'Configure your business GSTIN in Settings to enable statutory tax tagging.');

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20, vertical: isMobile ? 10 : 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 600;

          final leftContent = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: isMobile ? 32 : 38,
                height: isMobile ? 32 : 38,
                decoration: BoxDecoration(
                  color: hasGstin ? const Color(0xFFEFF6FF) : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.award,
                  color: hasGstin ? const Color(0xFF2563EB) : const Color(0xFFD97706),
                  size: isMobile ? 16 : 20,
                ),
              ),
              SizedBox(width: isMobile ? 10 : 14),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusTitle,
                      style: TextStyle(
                        fontSize: isMobile ? 12.5 : 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleText,
                      style: TextStyle(
                        fontSize: isMobile ? 10.5 : 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          );

          final rightContent = Column(
            crossAxisAlignment: isNarrow ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              Text(
                hasGstin ? gstin : 'Not Configured',
                style: TextStyle(
                  fontSize: isMobile ? 13 : 15,
                  fontWeight: FontWeight.w800,
                  color: hasGstin ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                stateCode.isNotEmpty || stateName.isNotEmpty
                    ? 'Place of Supply Code: ${stateCode.isNotEmpty ? stateCode : '—'}${stateName.isNotEmpty ? ' ($stateName)' : ''}'
                    : 'Place of Supply: Not specified',
                style: TextStyle(
                  fontSize: isMobile ? 10 : 11,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leftContent,
                SizedBox(height: isMobile ? 8 : 12),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                SizedBox(height: isMobile ? 6 : 10),
                rightContent,
              ],
            );
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(child: leftContent),
              const SizedBox(width: 16),
              rightContent,
            ],
          );
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 3. STAT METRIC CARDS (Image 1 & 2 vs Image 3 & 4)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMetricStatCards(bool isMobile) {
    final gstState = ref.read(gstStateProvider);
    if (_activeTab != 0) {
      final gstr3b = gstState.gstr3b.data;
      final isGstr2 = _activeTab == 1;
      // Tabs 1, 2, 3: 4 cards backed by /gst/reconciliations (Tab 1) or /gst/gstr3b (Tabs 2 & 3)
      return LayoutBuilder(
        builder: (context, constraints) {
          final card1 = _buildSingleStatCard(
            label: isGstr2 ? 'TOTAL PURCHASE OUTLAY' : 'TOTAL OUTPUT GST COLLECTED',
            value: _formatCurrency(
              isGstr2
                  ? gstState.gstr2TotalPurchaseOutlay
                  : gstr3b.totalOutputLiability,
            ),
            icon: LucideIcons.arrowUpRight,
            iconColor: const Color(0xFFE11D48),
            iconBgColor: const Color(0xFFFFF1F2),
          );

          final card2 = _buildSingleStatCard(
            label: 'ELIGIBLE ITC (CLAIMED GSTR-2B)',
            value: _formatCurrency(
              isGstr2 ? gstState.gstr2EligibleItc : gstr3b.itcAvailable,
            ),
            icon: LucideIcons.arrowDownLeft,
            iconColor: const Color(0xFF059669),
            iconBgColor: const Color(0xFFECFDF5),
          );

          final card3 = _buildSingleStatCard(
            label: isGstr2 ? 'VERIFIED BILLS' : 'NET GST PAYABLE LIABILITY',
            value: isGstr2
                ? '${gstState.gstr2VerifiedCount} / ${gstState.reconciliations.data.length}'
                : _formatCurrency(gstr3b.computedNetLiability),
            icon: isGstr2 ? LucideIcons.checkCircle2 : LucideIcons.ban,
            iconColor: isGstr2 ? const Color(0xFF2563EB) : const Color(0xFFDC2626),
            iconBgColor: isGstr2 ? const Color(0xFFEFF6FF) : const Color(0xFFFEF2F2),
          );

          final card4 = _buildSingleStatCard(
            label: isGstr2 ? 'TOTAL INPUT GST' : 'CUMULATIVE TAXABLE SALES',
            value: _formatCurrency(
              isGstr2 ? gstState.gstr2TotalInputGst : gstr3b.outwardTaxable,
            ),
            icon: LucideIcons.fileText,
            iconColor: const Color(0xFF2563EB),
            iconBgColor: const Color(0xFFEFF6FF),
          );

          if (constraints.maxWidth < 650) {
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
          }

          if (constraints.maxWidth < 1050) {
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

          return Row(
            children: [
              Expanded(child: card1),
              const SizedBox(width: 12),
              Expanded(child: card2),
              const SizedBox(width: 12),
              Expanded(child: card3),
              const SizedBox(width: 12),
              Expanded(child: card4),
            ],
          );
        },
      );
    }

    // 2 rows of 4 cards (8 cards total) for GSTR-1 (Sales) backed by /gst/invoices + /billing/invoices
    return LayoutBuilder(
      builder: (context, constraints) {
        final card1 = _buildSingleStatCard(
          label: 'TOTAL TAXABLE SALES',
          value: _formatCurrency(gstState.gstr1TotalTaxableSales),
          icon: LucideIcons.fileText,
          iconColor: const Color(0xFF2563EB),
          iconBgColor: const Color(0xFFEFF6FF),
        );

        final card2 = _buildSingleStatCard(
          label: 'TOTAL OUTPUT GST',
          value: _formatCurrency(gstState.gstr1TotalOutputGst),
          icon: LucideIcons.arrowUpRight,
          iconColor: const Color(0xFFE11D48),
          iconBgColor: const Color(0xFFFFF1F2),
        );

        final card3 = _buildSingleStatCard(
          label: 'TOTAL IGST',
          value: _formatCurrency(gstState.gstr1TotalIgst),
          icon: LucideIcons.zap,
          iconColor: const Color(0xFF7C3AED),
          iconBgColor: const Color(0xFFF5F3FF),
        );

        final card4 = _buildSingleStatCard(
          label: 'TOTAL CGST + SGST',
          value: _formatCurrency(gstState.gstr1TotalCgstSgst),
          icon: LucideIcons.circleDot,
          iconColor: const Color(0xFF059669),
          iconBgColor: const Color(0xFFECFDF5),
        );

        final card5 = _buildSingleStatCard(
          label: 'B2B INVOICES',
          value: '${gstState.gstr1B2bCount}',
          icon: LucideIcons.fileText,
          iconColor: const Color(0xFF4F46E5),
          iconBgColor: const Color(0xFFEEF2FF),
        );

        final card6 = _buildSingleStatCard(
          label: 'B2C INVOICES',
          value: '${gstState.gstr1B2cCount}',
          icon: LucideIcons.user,
          iconColor: const Color(0xFFD97706),
          iconBgColor: const Color(0xFFFFFBEB),
        );

        final card7 = _buildSingleStatCard(
          label: 'EXPORT INVOICES',
          value: '${gstState.gstr1ExportCount}',
          icon: LucideIcons.truck,
          iconColor: const Color(0xFF0D9488),
          iconBgColor: const Color(0xFFF0FDFA),
        );

        final card8 = _buildSingleStatCard(
          label: 'TOTAL COUNT',
          value: '${gstState.gstr1TotalCount}',
          icon: LucideIcons.activity,
          iconColor: const Color(0xFF64748B),
          iconBgColor: const Color(0xFFF1F5F9),
        );

        if (constraints.maxWidth < 650) {
          return Column(
            children: [
              card1,
              const SizedBox(height: 10),
              card2,
              const SizedBox(height: 10),
              card3,
              const SizedBox(height: 10),
              card4,
              const SizedBox(height: 10),
              card5,
              const SizedBox(height: 10),
              card6,
              const SizedBox(height: 10),
              card7,
              const SizedBox(height: 10),
              card8,
            ],
          );
        }

        if (constraints.maxWidth < 1050) {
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: card5),
                  const SizedBox(width: 12),
                  Expanded(child: card6),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: card7),
                  const SizedBox(width: 12),
                  Expanded(child: card8),
                ],
              ),
            ],
          );
        }

        return Column(
          children: [
            Row(
              children: [
                Expanded(child: card1),
                const SizedBox(width: 12),
                Expanded(child: card2),
                const SizedBox(width: 12),
                Expanded(child: card3),
                const SizedBox(width: 12),
                Expanded(child: card4),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: card5),
                const SizedBox(width: 12),
                Expanded(child: card6),
                const SizedBox(width: 12),
                Expanded(child: card7),
                const SizedBox(width: 12),
                Expanded(child: card8),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildSingleStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
  }) {
    final isMobile = Theme.of(context).platform != TargetPlatform.macOS;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 18, vertical: isMobile ? 10 : 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isMobile ? 8.5 : 9.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF64748B),
                    letterSpacing: 0.3,
                  ),
                ),
                SizedBox(height: isMobile ? 4 : 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: isMobile ? 15 : 19,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: isMobile ? 6 : 10),
          Container(
            width: isMobile ? 30 : 36,
            height: isMobile ? 30 : 36,
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Icon(icon, size: isMobile ? 15 : 18, color: iconColor),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 4. FOUR TAB NAVIGATION PILLS (Image 1, 2, 3, 4)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTabBar(bool isMobile) {
    final tabs = [
      _GstTabConfig(
        label: 'GSTR-1 (Sales)',
        icon: LucideIcons.fileText,
        activeColor: const Color(0xFFE11D48), // Magenta (Image 1 & 2)
      ),
      _GstTabConfig(
        label: 'GSTR-2 (Purchase)',
        icon: LucideIcons.refreshCw,
        activeColor: const Color(0xFF2563EB), // Royal Blue (Image 3 & 4)
      ),
      _GstTabConfig(
        label: 'GSTR-3B (Liability)',
        icon: LucideIcons.percent,
        activeColor: const Color(0xFF7C3AED), // Solid Purple
      ),
      _GstTabConfig(
        label: 'GSTR-9 (Annual)',
        icon: LucideIcons.award,
        activeColor: const Color(0xFFD97706), // Solid Amber
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final tab = tabs[index];
          final isActive = _activeTab == index;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _selectTab(index),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isActive ? tab.activeColor : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isActive ? tab.activeColor : const Color(0xFFE2E8F0),
                    ),
                    boxShadow: isActive
                        ? [
                            BoxShadow(
                              color: tab.activeColor.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : [],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tab.icon,
                        size: 14,
                        color: isActive ? Colors.white : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        tab.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                          color: isActive ? Colors.white : const Color(0xFF475569),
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
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 5. TAB 0: GSTR-1 (Sales) CONTENT (Image 1 & 2)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildGstr1Content(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1.0),
        boxShadow: const [],
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(isMobile ? 12 : 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search Bar (Image 1 & 2)
          Container(
            height: isMobile ? 36 : 42,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: TextStyle(fontSize: isMobile ? 11.5 : 13, color: const Color(0xFF0F172A)),
              decoration: InputDecoration(
                hintText: 'Search GST invoices or state...',
                hintStyle: TextStyle(fontSize: isMobile ? 11 : 12.5, color: const Color(0xFF94A3B8)),
                prefixIcon: Icon(LucideIcons.search, size: isMobile ? 14 : 16, color: const Color(0xFF94A3B8)),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(LucideIcons.x, size: isMobile ? 12 : 14, color: const Color(0xFF94A3B8)),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
                contentPadding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 14, vertical: isMobile ? 8 : 11),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          SizedBox(height: isMobile ? 10 : 18),

          // Invoices Table (Desktop) or Mobile Cards (Mobile)
          if (isMobile)
            _buildMobileGstr1List()
          else
            LayoutBuilder(
            builder: (context, constraints) {
              final minWidth = isMobile ? 680.0 : 1100.0;
              final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      // Header Row
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 20, vertical: isMobile ? 8 : 16),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1.0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(flex: 14, child: _buildSortableHeader('INVOICE NO')),
                            Expanded(flex: 16, child: _buildSortableHeader('CUSTOMER')),
                            Expanded(flex: 14, child: _buildSortableHeader('GSTIN')),
                            Expanded(flex: 10, child: _buildSortableHeader('TYPE')),
                            Expanded(flex: 16, child: _buildSortableHeader('PLACE OF SUPPLY')),
                            Expanded(flex: 13, child: _buildSortableHeader('TAXABLE VALUE')),
                            Expanded(flex: 11, child: _buildSortableHeader('CGST/SGST')),
                            Expanded(flex: 10, child: _buildSortableHeader('IGST')),
                            Expanded(flex: 12, child: _buildSortableHeader('TOTAL GST')),
                            Expanded(flex: 14, child: _buildSortableHeader('STATUS')),
                            Expanded(flex: 10, child: _buildSortableHeader('ACTIONS')),
                          ],
                        ),
                      ),

                      // Rows
                      if (ref.read(gstStateProvider).invoices.isLoading &&
                          _gstr1Invoices.isEmpty)
                        _buildGstInlineState(
                          isLoading: true,
                          error: null,
                          hasData: false,
                          onRetry: () => ref
                              .read(gstStateProvider.notifier)
                              .loadTabIfNeeded(0, force: true),
                          emptyTitle: 'No GST sales invoices recorded yet.',
                          emptySubtitle:
                              'Click "+ Generate GST Invoice" to create a GST invoice.',
                        )
                      else if (ref.read(gstStateProvider).invoices.error != null &&
                          _gstr1Invoices.isEmpty)
                        _buildGstInlineState(
                          isLoading: false,
                          error: ref.read(gstStateProvider).invoices.error,
                          hasData: false,
                          onRetry: () => ref
                              .read(gstStateProvider.notifier)
                              .loadTabIfNeeded(0, force: true),
                          emptyTitle: 'No GST sales invoices recorded yet.',
                          emptySubtitle:
                              'Click "+ Generate GST Invoice" to create a GST invoice.',
                        )
                      else if (_filteredGstr1.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 50),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(LucideIcons.fileSpreadsheet, size: 28, color: Color(0xFF94A3B8)),
                                SizedBox(height: 12),
                                Text(
                                  'No GST invoices matching search.',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._filteredGstr1.map((inv) {
                          return Container(
                            padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 20, vertical: isMobile ? 7 : 16),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                            ),
                            child: Row(
                              children: [
                                // INVOICE NO
                                Expanded(
                                  flex: 14,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(inv.invNo, style: TextStyle(fontSize: isMobile ? 11.5 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                                      const SizedBox(height: 2),
                                      Text(inv.date, style: TextStyle(fontSize: isMobile ? 9.5 : 11, color: const Color(0xFF64748B))),
                                    ],
                                  ),
                                ),
                                // CUSTOMER
                                Expanded(
                                  flex: 16,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(inv.customer, style: TextStyle(fontSize: isMobile ? 11.5 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                                      const SizedBox(height: 2),
                                      Text(inv.gstin, style: TextStyle(fontSize: isMobile ? 9.5 : 10.5, color: const Color(0xFF64748B))),
                                    ],
                                  ),
                                ),
                                // GSTIN
                                Expanded(
                                  flex: 14,
                                  child: Text(inv.gstin, style: TextStyle(fontSize: isMobile ? 11 : 12.5, fontWeight: FontWeight.w600, color: const Color(0xFF334155))),
                                ),
                                // TYPE
                                Expanded(
                                  flex: 10,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 8, vertical: isMobile ? 2.5 : 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        inv.type,
                                        style: TextStyle(fontSize: isMobile ? 9.5 : 11, fontWeight: FontWeight.bold, color: const Color(0xFF2563EB)),
                                      ),
                                    ),
                                  ),
                                ),
                                // PLACE OF SUPPLY
                                Expanded(
                                  flex: 16,
                                  child: Text(inv.pos, style: TextStyle(fontSize: isMobile ? 11 : 12.5, color: const Color(0xFF334155))),
                                ),
                                // TAXABLE VALUE
                                Expanded(
                                  flex: 13,
                                  child: Text(
                                    _formatCurrency(inv.taxableValue),
                                    style: TextStyle(fontSize: isMobile ? 11.5 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                                  ),
                                ),
                                // CGST/SGST
                                Expanded(
                                  flex: 11,
                                  child: Text(inv.cgstSgst, style: TextStyle(fontSize: isMobile ? 11 : 12.5, color: const Color(0xFF64748B))),
                                ),
                                // IGST
                                Expanded(
                                  flex: 10,
                                  child: Text(inv.igst, style: TextStyle(fontSize: isMobile ? 11 : 12.5, color: const Color(0xFF64748B))),
                                ),
                                // TOTAL GST
                                Expanded(
                                  flex: 12,
                                  child: Text(
                                    _formatCurrency(inv.totalGst),
                                    style: TextStyle(fontSize: isMobile ? 11.5 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF2563EB)),
                                  ),
                                ),
                                // STATUS
                                Expanded(
                                  flex: 14,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(inv.status, style: TextStyle(fontSize: isMobile ? 9.5 : 11, fontWeight: FontWeight.bold, color: const Color(0xFF166534))),
                                      const SizedBox(height: 2),
                                      Text(inv.irnStatus, style: TextStyle(fontSize: isMobile ? 9 : 10, fontWeight: FontWeight.w600, color: const Color(0xFF166534))),
                                    ],
                                  ),
                                ),
                                // ACTIONS (QR code + Delete from Image 2!)
                                Expanded(
                                  flex: 10,
                                  child: Row(
                                    children: [
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => _openQrCodeModal(inv),
                                          borderRadius: BorderRadius.circular(4),
                                          child: Container(
                                            padding: EdgeInsets.all(isMobile ? 4.5 : 6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEFF6FF),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Icon(LucideIcons.qrCode, size: isMobile ? 12 : 14, color: const Color(0xFF2563EB)),
                                          ),
                                        ),
                                      ),
                                      SizedBox(width: isMobile ? 4 : 6),
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => _handleDeleteGstr1Invoice(inv),
                                          borderRadius: BorderRadius.circular(4),
                                          child: Container(
                                            padding: EdgeInsets.all(isMobile ? 4.5 : 6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEE2E2),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Icon(LucideIcons.trash2, size: isMobile ? 12 : 14, color: const Color(0xFFDC2626)),
                                          ),
                                        ),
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
        ],
      ),
    );
  }

  /// Mobile-optimized responsive card list for GSTR-1 Invoices
  Widget _buildMobileGstr1List() {
    final invAsync = ref.read(gstStateProvider).invoices;
    if ((invAsync.isLoading || invAsync.error != null) &&
        _gstr1Invoices.isEmpty) {
      return _buildGstInlineState(
        isLoading: invAsync.isLoading,
        error: invAsync.error,
        hasData: false,
        onRetry: () => ref
            .read(gstStateProvider.notifier)
            .loadTabIfNeeded(0, force: true),
        emptyTitle: 'No GST sales invoices recorded yet.',
        emptySubtitle:
            'Click "+ Generate GST Invoice" to create a GST invoice.',
      );
    }
    if (_filteredGstr1.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.fileSpreadsheet, size: 28, color: Color(0xFF94A3B8)),
              SizedBox(height: 12),
              Text(
                'No GST invoices matching search.',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: _filteredGstr1.map((inv) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Invoice number & Type badge + Status badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                inv.invNo,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                inv.type,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          inv.date,
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          inv.status,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF166534),
                          ),
                        ),
                        if (inv.irnStatus.isNotEmpty)
                          Text(
                            inv.irnStatus,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF166534),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Customer & GSTIN & POS
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      inv.customer,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(LucideIcons.fileCheck2, size: 12, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            inv.gstin,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF64748B),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(LucideIcons.mapPin, size: 12, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'POS: ${inv.pos}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Taxable value & Total GST
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Taxable Value',
                          style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatCurrency(inv.taxableValue),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total GST',
                          style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatCurrency(inv.totalGst),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'CGST/SGST: ${inv.cgstSgst}',
                      style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'IGST: ${inv.igst}',
                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              const SizedBox(height: 8),

              // Actions (QR Code button and Delete button)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openQrCodeModal(inv),
                      icon: const Icon(LucideIcons.qrCode, size: 14),
                      label: const Text(
                        'E-Invoice QR',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2563EB),
                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                        backgroundColor: const Color(0xFFEFF6FF),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      setState(() => _gstr1Invoices.remove(inv));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Invoice "${inv.invNo}" removed.'),
                          backgroundColor: const Color(0xFFDC2626),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(LucideIcons.trash2, size: 16, color: Color(0xFFDC2626)),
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

  // ═══════════════════════════════════════════════════════════════
  // 6. TAB 1: GSTR-2 (Purchase) CONTENT (Image 3 & 4)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildGstr2Content(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.all(isMobile ? 12 : 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row with Title and + Verify Vendor Invoice button (Image 3 & 4)
          if (isMobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'GSTR-2B Purchase ITC Reconciliations',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openVerifyVendorInvoiceModal(),
                    icon: const Icon(LucideIcons.plus, size: 13),
                    label: const Text(
                      'Run GST Reconciliation',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'GSTR-2B Purchase ITC Reconciliations',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openVerifyVendorInvoiceModal(),
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: const Text(
                    'Run GST Reconciliation',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          SizedBox(height: isMobile ? 10 : 18),

          // Reconciliations Table (Desktop) or Mobile Cards (Mobile)
          if (isMobile)
            _buildMobileGstr2List()
          else
            LayoutBuilder(
            builder: (context, constraints) {
              final minWidth = isMobile ? 680.0 : 1150.0;
              final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      // Header Row
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 20, vertical: isMobile ? 8 : 16),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1.0),
                          ),
                        ),
                        child: Row(
                          children: const [
                            Expanded(flex: 16, child: _TableHeaderText('Vendor GSTIN')),
                            Expanded(flex: 14, child: _TableHeaderText('Vendor Name')),
                            Expanded(flex: 14, child: _TableHeaderText('Invoice No')),
                            Expanded(flex: 12, child: _TableHeaderText('Date')),
                            Expanded(flex: 12, child: _TableHeaderText('Total Value')),
                            Expanded(flex: 12, child: _TableHeaderText('GST Amt')),
                            Expanded(flex: 18, child: _TableHeaderText('CGST/SGST/IGST')),
                            Expanded(flex: 12, child: _TableHeaderText('Eligible ITC')),
                            Expanded(flex: 12, child: _TableHeaderText('Status')),
                            Expanded(flex: 14, child: _TableHeaderText('Actions')),
                          ],
                        ),
                      ),

                      // Rows
                      if (ref.read(gstStateProvider).reconciliations.isLoading &&
                          _vendorInvoices.isEmpty)
                        _buildGstInlineState(
                          isLoading: true,
                          error: null,
                          hasData: false,
                          onRetry: () => ref
                              .read(gstStateProvider.notifier)
                              .loadTabIfNeeded(1, force: true),
                          emptyTitle: 'No purchase ITC records found.',
                          emptySubtitle:
                              'Run GST reconciliation to fetch GSTR-2A/2B purchase matches.',
                        )
                      else if (ref.read(gstStateProvider).reconciliations.error !=
                              null &&
                          _vendorInvoices.isEmpty)
                        _buildGstInlineState(
                          isLoading: false,
                          error: ref.read(gstStateProvider).reconciliations.error,
                          hasData: false,
                          onRetry: () => ref
                              .read(gstStateProvider.notifier)
                              .loadTabIfNeeded(1, force: true),
                          emptyTitle: 'No purchase ITC records found.',
                          emptySubtitle:
                              'Run GST reconciliation to fetch GSTR-2A/2B purchase matches.',
                        )
                      else if (_vendorInvoices.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 60),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(LucideIcons.fileSearch, size: 28, color: Color(0xFF94A3B8)),
                                SizedBox(height: 12),
                                Text(
                                  'No purchase ITC records found.',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._vendorInvoices.map((v) {
                          final isVerified = v.status.toUpperCase() == 'VERIFIED' || v.status.toUpperCase() == 'MATCHED';

                          return Container(
                            padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 20, vertical: isMobile ? 7 : 16),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                            ),
                            child: Row(
                              children: [
                                // Vendor GSTIN
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    v.gstin,
                                    style: TextStyle(fontSize: isMobile ? 11 : 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                                  ),
                                ),
                                // Vendor Name (Green bold as in Image 3)
                                Expanded(
                                  flex: 14,
                                  child: Text(
                                    v.vendor,
                                    style: TextStyle(fontSize: isMobile ? 11.5 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF166534)),
                                  ),
                                ),
                                // Invoice No (Green bold as in Image 3)
                                Expanded(
                                  flex: 14,
                                  child: Text(
                                    v.invNo,
                                    style: TextStyle(fontSize: isMobile ? 11.5 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF166534)),
                                  ),
                                ),
                                // Date
                                Expanded(
                                  flex: 12,
                                  child: Text(
                                    v.date,
                                    style: TextStyle(fontSize: isMobile ? 10.5 : 12, color: const Color(0xFF64748B))),
                                ),
                                // Total Value
                                Expanded(
                                  flex: 12,
                                  child: Text(
                                    _formatCurrency(v.totalVal),
                                    style: TextStyle(fontSize: isMobile ? 11.5 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                                  ),
                                ),
                                // GST Amt
                                Expanded(
                                  flex: 12,
                                  child: Text(
                                    _formatCurrency(v.gstAmt),
                                    style: TextStyle(fontSize: isMobile ? 11 : 12.5, color: const Color(0xFF334155)),
                                  ),
                                ),
                                // CGST/SGST/IGST
                                Expanded(
                                  flex: 18,
                                  child: Text(
                                    v.split,
                                    style: TextStyle(fontSize: isMobile ? 10.5 : 12, color: const Color(0xFF64748B)),
                                  ),
                                ),
                                // Eligible ITC (Bold Blue as in Image 3)
                                Expanded(
                                  flex: 12,
                                  child: Text(
                                    _formatCurrency(v.eligibleItc),
                                    style: TextStyle(fontSize: isMobile ? 11.5 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF2563EB)),
                                  ),
                                ),
                                // Status badge
                                Expanded(
                                  flex: 12,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 8, vertical: isMobile ? 2.5 : 3),
                                      decoration: BoxDecoration(
                                        color: isVerified ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        v.status,
                                        style: TextStyle(
                                          fontSize: isMobile ? 9 : 10,
                                          fontWeight: FontWeight.bold,
                                          color: isVerified ? const Color(0xFF166534) : const Color(0xFF475569),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                // Actions (Verify button + Delete trash button)
                                Expanded(
                                  flex: 14,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => _openVerifyVendorInvoiceModal(initialItem: v),
                                          borderRadius: BorderRadius.circular(4),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(horizontal: isMobile ? 7 : 10, vertical: isMobile ? 3 : 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEFF6FF),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'Verify',
                                              style: TextStyle(fontSize: isMobile ? 9.5 : 11, fontWeight: FontWeight.bold, color: const Color(0xFF2563EB)),
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(width: isMobile ? 4 : 8),
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () {
                                            setState(() => _vendorInvoices.remove(v));
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Vendor record "${v.invNo}" removed.'),
                                                backgroundColor: const Color(0xFFDC2626),
                                                behavior: SnackBarBehavior.floating,
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                              ),
                                            );
                                          },
                                          borderRadius: BorderRadius.circular(4),
                                          child: Container(
                                            padding: EdgeInsets.all(isMobile ? 3 : 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEE2E2),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Icon(LucideIcons.trash2, size: isMobile ? 12 : 14, color: const Color(0xFFDC2626)),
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
                        }),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Mobile-optimized responsive card list for GSTR-2 Purchase ITC records
  Widget _buildMobileGstr2List() {
    final recAsync = ref.read(gstStateProvider).reconciliations;
    if ((recAsync.isLoading || recAsync.error != null) &&
        _vendorInvoices.isEmpty) {
      return _buildGstInlineState(
        isLoading: recAsync.isLoading,
        error: recAsync.error,
        hasData: false,
        onRetry: () => ref
            .read(gstStateProvider.notifier)
            .loadTabIfNeeded(1, force: true),
        emptyTitle: 'No purchase ITC records found.',
        emptySubtitle:
            'Run GST reconciliation to fetch GSTR-2A/2B purchase matches.',
      );
    }
    if (_vendorInvoices.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.fileSearch, size: 28, color: Color(0xFF94A3B8)),
              SizedBox(height: 12),
              Text(
                'No purchase ITC records found.',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: _vendorInvoices.map((v) {
        final isVerified = v.status.toUpperCase() == 'VERIFIED' || v.status.toUpperCase() == 'MATCHED';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Vendor & Status
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v.vendor,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF166534),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'GSTIN: ${v.gstin}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: isVerified ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      v.status,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isVerified ? const Color(0xFF166534) : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Invoice & Date
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(LucideIcons.fileText, size: 13, color: Color(0xFF64748B)),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              v.invNo,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      v.date,
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Financial Values
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Value',
                          style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatCurrency(v.totalVal),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Eligible ITC',
                          style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatCurrency(v.eligibleItc),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    'GST: ${_formatCurrency(v.gstAmt)}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '(${v.split})',
                      style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              const SizedBox(height: 8),

              // Actions: Verify and Delete
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openVerifyVendorInvoiceModal(initialItem: v),
                      icon: const Icon(LucideIcons.checkCheck, size: 14),
                      label: const Text(
                        'Verify / Reconcile',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2563EB),
                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                        backgroundColor: const Color(0xFFEFF6FF),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      setState(() => _vendorInvoices.remove(v));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Vendor record "${v.invNo}" removed.'),
                          backgroundColor: const Color(0xFFDC2626),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(LucideIcons.trash2, size: 16, color: Color(0xFFDC2626)),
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

  // ═══════════════════════════════════════════════════════════════
  // 7. TAB 2: GSTR-3B (Liability) CONTENT (Image 1 & 2)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildGstr3bContent(bool isMobile) {
    final gstr3bAsync = ref.read(gstStateProvider).gstr3b;
    final gstr3b = gstr3bAsync.data;
    final statusLabel = gstr3bAsync.isLoading
        ? 'Syncing...'
        : (gstr3bAsync.hasError ? 'Sync Error' : 'Status: ${gstr3b.status}');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      child: gstr3bAsync.isLoading && !gstr3bAsync.isLoaded
          ? _buildGstInlineState(
              isLoading: true,
              error: null,
              hasData: false,
              onRetry: () => ref
                  .read(gstStateProvider.notifier)
                  .loadTabIfNeeded(2, force: true),
              emptyTitle: 'No GSTR-3B summary available.',
              emptySubtitle: 'Record sales or purchases to compute GSTR-3B.',
            )
          : gstr3bAsync.error != null && !gstr3bAsync.isLoaded
              ? _buildGstInlineState(
                  isLoading: false,
                  error: gstr3bAsync.error,
                  hasData: false,
                  onRetry: () => ref
                      .read(gstStateProvider.notifier)
                      .loadTabIfNeeded(2, force: true),
                  emptyTitle: 'No GSTR-3B summary available.',
                  emptySubtitle: 'Record sales or purchases to compute GSTR-3B.',
                )
              : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top badges + Download Report button
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 600;

              final badges = Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: isMobile ? 8 : 12,
                runSpacing: 6,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 10, vertical: isMobile ? 3 : 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3E8FF),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'GSTR-3B COMPLIANCE',
                      style: TextStyle(
                        fontSize: isMobile ? 9.5 : 11,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF7C3AED),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.checkCircle2,
                        size: isMobile ? 13 : 15,
                        color: const Color(0xFF16A34A),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: isMobile ? 11 : 12.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF16A34A),
                        ),
                      ),
                    ],
                  ),
                ],
              );

              final downloadBtn = ElevatedButton.icon(
                onPressed: _downloadGstr3bReport,
                icon: Icon(LucideIcons.download, size: isMobile ? 13 : 15),
                label: Text(
                  'Download Report',
                  style: TextStyle(fontSize: isMobile ? 11.5 : 12.5, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6D28D9),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: isMobile ? 8 : 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              );

              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    badges,
                    SizedBox(height: isMobile ? 8 : 12),
                    downloadBtn,
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  badges,
                  downloadBtn,
                ],
              );
            },
          ),
          SizedBox(height: isMobile ? 10 : 14),

          // Title & Subtitle
          Text(
            'Self-Declared Summary Return (Monthly)',
            style: TextStyle(
              fontSize: isMobile ? 16 : 20,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Aggregate outward liabilities set off against eligible input tax credits.',
            style: TextStyle(
              fontSize: isMobile ? 11 : 12.5,
              color: const Color(0xFF64748B),
            ),
          ),
          SizedBox(height: isMobile ? 12 : 20),

          // Two boxes: Outward supplies & Eligible ITC
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 780;

              final leftBox = Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF5FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF3E8FF)),
                ),
                padding: EdgeInsets.all(isMobile ? 12 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OUTWARD TAXABLE SUPPLIES (SALES)',
                      style: TextStyle(
                        fontSize: isMobile ? 10.5 : 11.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF7E22CE),
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: isMobile ? 10 : 16),
                    _buildTaxSummaryRow(
                      label: 'Taxable Value:',
                      value: _formatCurrency(gstr3b.outwardTaxable),
                      labelColor: const Color(0xFF6B21A8),
                      valueColor: const Color(0xFF0F172A),
                    ),
                    SizedBox(height: isMobile ? 8 : 12),
                    _buildTaxSummaryRow(
                      label: 'Integrated Tax (IGST):',
                      value: _formatCurrency(gstr3b.igst),
                      labelColor: const Color(0xFF6B21A8),
                      valueColor: const Color(0xFF0F172A),
                    ),
                    SizedBox(height: isMobile ? 8 : 12),
                    _buildTaxSummaryRow(
                      label: 'Central Tax (CGST):',
                      value: _formatCurrency(gstr3b.cgst),
                      labelColor: const Color(0xFF6B21A8),
                      valueColor: const Color(0xFF0F172A),
                    ),
                    SizedBox(height: isMobile ? 8 : 12),
                    _buildTaxSummaryRow(
                      label: 'State Tax (SGST):',
                      value: _formatCurrency(gstr3b.sgst),
                      labelColor: const Color(0xFF6B21A8),
                      valueColor: const Color(0xFF0F172A),
                    ),
                    SizedBox(height: isMobile ? 10 : 16),
                    const Divider(height: 1, color: Color(0xFFE9D5FF)),
                    SizedBox(height: isMobile ? 10 : 14),
                    _buildTaxSummaryRow(
                      label: 'Total Liability:',
                      value: _formatCurrency(gstr3b.totalOutputLiability),
                      labelColor: const Color(0xFF6B21A8),
                      valueColor: const Color(0xFF7C3AED),
                      isBold: true,
                      valueFontSize: isMobile ? 13 : 15,
                    ),
                  ],
                ),
              );

              final rightBox = Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFDCFCE7)),
                ),
                padding: EdgeInsets.all(isMobile ? 12 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ELIGIBLE INPUT TAX CREDIT (ITC)',
                      style: TextStyle(
                        fontSize: isMobile ? 10.5 : 11.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF15803D),
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: isMobile ? 10 : 16),
                    _buildTaxSummaryRow(
                      label: 'Eligible IGST Available:',
                      value: gstr3b.eligibleIgst != null
                          ? _formatCurrency(gstr3b.eligibleIgst!)
                          : 'Not provided',
                      labelColor: const Color(0xFF166534),
                      valueColor: const Color(0xFF0F172A),
                    ),
                    SizedBox(height: isMobile ? 8 : 12),
                    _buildTaxSummaryRow(
                      label: 'Eligible Central Tax (CGST):',
                      value: gstr3b.eligibleCgst != null
                          ? _formatCurrency(gstr3b.eligibleCgst!)
                          : 'Not provided',
                      labelColor: const Color(0xFF166534),
                      valueColor: const Color(0xFF0F172A),
                    ),
                    SizedBox(height: isMobile ? 8 : 12),
                    _buildTaxSummaryRow(
                      label: 'Eligible State Tax (SGST):',
                      value: gstr3b.eligibleSgst != null
                          ? _formatCurrency(gstr3b.eligibleSgst!)
                          : 'Not provided',
                      labelColor: const Color(0xFF166534),
                      valueColor: const Color(0xFF0F172A),
                    ),
                    SizedBox(height: isMobile ? 8 : 12),
                    _buildTaxSummaryRow(
                      label: 'Ineligible/Blocked Credit:',
                      value: gstr3b.ineligibleItc != null
                          ? _formatCurrency(gstr3b.ineligibleItc!)
                          : 'Not provided',
                      labelColor: const Color(0xFF166534),
                      valueColor: const Color(0xFF0F172A),
                    ),
                    SizedBox(height: isMobile ? 10 : 16),
                    const Divider(height: 1, color: Color(0xFFBBF7D0)),
                    SizedBox(height: isMobile ? 10 : 14),
                    _buildTaxSummaryRow(
                      label: 'Total Claimable ITC:',
                      value: _formatCurrency(gstr3b.itcAvailable),
                      labelColor: const Color(0xFF166534),
                      valueColor: const Color(0xFF15803D),
                      isBold: true,
                      valueFontSize: isMobile ? 13 : 15,
                    ),
                  ],
                ),
              );

              if (isNarrow) {
                return Column(
                  children: [
                    leftBox,
                    SizedBox(height: isMobile ? 10 : 16),
                    rightBox,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: leftBox),
                  const SizedBox(width: 16),
                  Expanded(child: rightBox),
                ],
              );
            },
          ),
          SizedBox(height: isMobile ? 12 : 20),

          // Bottom Card: FINAL NET TAX LIABILITY PAYABLE (CASH OUTFLOW) (Image 2)
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFECDD3)),
            ),
            padding: EdgeInsets.all(isMobile ? 12 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FINAL NET TAX LIABILITY PAYABLE (CASH OUTFLOW)',
                  style: TextStyle(
                    fontSize: isMobile ? 10.5 : 11.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFBE123C),
                    letterSpacing: 0.5,
                  ),
                ),
                SizedBox(height: isMobile ? 10 : 14),
                LayoutBuilder(
                  builder: (context, c) {
                    final isNarrow = c.maxWidth < 620;

                    Widget card(String label, String value) {
                      return Container(
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: isMobile ? 9 : 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECDD3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: isMobile ? 9.5 : 11,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            SizedBox(height: isMobile ? 3 : 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                value,
                                style: TextStyle(
                                  fontSize: isMobile ? 15 : 18,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFDC2626),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    final c1 = card(
                      'Net IGST Payable',
                      gstr3b.netIgst != null
                          ? _formatCurrency(gstr3b.netIgst!)
                          : 'Not provided',
                    );
                    final c2 = card(
                      'Net CGST Payable',
                      gstr3b.netCgst != null
                          ? _formatCurrency(gstr3b.netCgst!)
                          : 'Not provided',
                    );
                    final c3 = card(
                      'Net SGST Payable',
                      gstr3b.netSgst != null
                          ? _formatCurrency(gstr3b.netSgst!)
                          : 'Not provided',
                    );

                    if (isNarrow) {
                      return Column(
                        children: [
                          c1,
                          SizedBox(height: isMobile ? 6 : 10),
                          c2,
                          SizedBox(height: isMobile ? 6 : 10),
                          c3,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: c1),
                        const SizedBox(width: 12),
                        Expanded(child: c2),
                        const SizedBox(width: 12),
                        Expanded(child: c3),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaxSummaryRow({
    required String label,
    required String value,
    required Color labelColor,
    required Color valueColor,
    bool isBold = false,
    double valueFontSize = 13,
  }) {
    final isMobile = Theme.of(context).platform != TargetPlatform.macOS;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isMobile ? 11 : 12.5,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
              color: labelColor,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: TextStyle(
                fontSize: isMobile ? (valueFontSize > 13 ? 13.5 : 11.5) : valueFontSize,
                fontWeight: isBold ? FontWeight.w800 : FontWeight.w700,
                color: valueColor,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 8. TAB 3: GSTR-9 (Annual) CONTENT (Image 3 & 4)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildGstr9Content(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with Title + Dropdown & Export PDF button
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 650;

              final titleSection = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GSTR-9 Annual Return',
                    style: TextStyle(
                      fontSize: isMobile ? 14 : 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Financial Year Summary & Reconciliation',
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12.5,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              );

              final actionsSection = isMobile
                  ? Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        PopupMenuButton<String>(
                          initialValue: _selectedGstr9Fy,
                          tooltip: 'Select Financial Year',
                          onSelected: (val) {
                            setState(() {
                              _selectedGstr9Fy = val;
                            });
                            ref
                                .read(gstStateProvider.notifier)
                                .selectFinancialYear(val);
                          },
                          offset: const Offset(0, 36),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          itemBuilder: (context) => [
                            _buildFyMenuItem('2024-25'),
                            _buildFyMenuItem('2025-26'),
                            _buildFyMenuItem('2026-27'),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFCBD5E1)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _selectedGstr9Fy,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(LucideIcons.chevronDown, size: 12, color: Color(0xFF64748B)),
                              ],
                            ),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: _exportGstr9Pdf,
                          icon: const Icon(LucideIcons.download, size: 13),
                          label: const Text(
                            'Export Annual PDF',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // FY Dropdown menu button (Image 3 & 4)
                        PopupMenuButton<String>(
                          initialValue: _selectedGstr9Fy,
                          tooltip: 'Select Financial Year',
                          onSelected: (val) {
                            setState(() {
                              _selectedGstr9Fy = val;
                            });
                            ref
                                .read(gstStateProvider.notifier)
                                .selectFinancialYear(val);
                          },
                          offset: const Offset(0, 42),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          itemBuilder: (context) => [
                            _buildFyMenuItem('2024-25'),
                            _buildFyMenuItem('2025-26'),
                            _buildFyMenuItem('2026-27'),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFCBD5E1)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _selectedGstr9Fy,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(LucideIcons.chevronDown, size: 14, color: Color(0xFF64748B)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Export Annual PDF button
                        ElevatedButton.icon(
                          onPressed: _exportGstr9Pdf,
                          icon: const Icon(LucideIcons.download, size: 14),
                          label: const Text(
                            'Export Annual PDF',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    );

              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleSection,
                    SizedBox(height: isMobile ? 10 : 14),
                    actionsSection,
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  titleSection,
                  actionsSection,
                ],
              );
            },
          ),
          SizedBox(height: isMobile ? 14 : 24),

          // Dynamic GSTR-9 State (Loading / Error / Empty / Data)
          Builder(
            builder: (context) {
              final gstr9Async = ref.read(gstStateProvider).gstr9;
              final gstr9 = gstr9Async.data;
              if (gstr9Async.isLoading && !gstr9.hasData) {
                return _buildGstInlineState(
                  isLoading: true,
                  error: null,
                  hasData: false,
                  onRetry: () => ref
                      .read(gstStateProvider.notifier)
                      .selectFinancialYear(_selectedGstr9Fy),
                  emptyTitle: 'No annual GST data found for FY ${gstr9.financialYear}',
                  emptySubtitle:
                      'Create sales invoices and purchase bills for the selected financial year.',
                );
              }
              if (gstr9Async.error != null && !gstr9.hasData) {
                return _buildGstInlineState(
                  isLoading: false,
                  error: gstr9Async.error,
                  hasData: false,
                  onRetry: () => ref
                      .read(gstStateProvider.notifier)
                      .selectFinancialYear(_selectedGstr9Fy),
                  emptyTitle: 'No annual GST data found for FY ${gstr9.financialYear}',
                  emptySubtitle:
                      'Create sales invoices and purchase bills for the selected financial year.',
                );
              }
              if (gstr9.hasData) {
                return Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(isMobile ? 14 : 22),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GSTR-9 Annual Summary (FY ${gstr9.financialYear})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF92400E),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildTaxSummaryRow(
                        label: 'Total Outward Taxable:',
                        value: _formatCurrency(gstr9.totalOutwardTaxable),
                        labelColor: const Color(0xFF78350F),
                        valueColor: const Color(0xFF0F172A),
                      ),
                      const SizedBox(height: 8),
                      _buildTaxSummaryRow(
                        label: 'Total Output Tax:',
                        value: _formatCurrency(gstr9.totalOutputTax),
                        labelColor: const Color(0xFF78350F),
                        valueColor: const Color(0xFF0F172A),
                      ),
                      const SizedBox(height: 8),
                      _buildTaxSummaryRow(
                        label: 'Total ITC Claimed:',
                        value: _formatCurrency(gstr9.totalItcClaimed),
                        labelColor: const Color(0xFF78350F),
                        valueColor: const Color(0xFF059669),
                      ),
                      const SizedBox(height: 8),
                      _buildTaxSummaryRow(
                        label: 'Total Tax Paid:',
                        value: _formatCurrency(gstr9.totalTaxPaid),
                        labelColor: const Color(0xFF78350F),
                        valueColor: const Color(0xFF0F172A),
                        isBold: true,
                      ),
                    ],
                  ),
                );
              }
              return Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 24, vertical: isMobile ? 24 : 48),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFF1F5F9), width: 1.5),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: isMobile ? 44 : 58,
                      height: isMobile ? 44 : 58,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          LucideIcons.award,
                          size: isMobile ? 22 : 30,
                          color: const Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                    SizedBox(height: isMobile ? 12 : 18),
                    Text(
                      'No annual GST data found for $_selectedGstr9Fy',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: isMobile ? 13.5 : 16.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Text(
                        'Create sales invoices and purchase bills for the selected financial year to automatically generate your GSTR-9 Annual Return and statutory summaries.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: isMobile ? 11 : 12.5,
                          color: const Color(0xFF64748B),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _buildFyMenuItem(String fy) {
    final isSelected = _selectedGstr9Fy == fy;
    return PopupMenuItem<String>(
      value: fy,
      height: 38,
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: isSelected
                ? const Icon(LucideIcons.check, size: 14, color: Color(0xFF0F172A))
                : null,
          ),
          const SizedBox(width: 4),
          Text(
            fy,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSortableHeader(String text) {
    final isMobile = Theme.of(context).platform != TargetPlatform.macOS;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: isMobile ? 10.5 : 13,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1E293B),
              letterSpacing: 0.2,
            ),
          ),
        ),
        const SizedBox(width: 3),
        Container(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 3 : 4, vertical: isMobile ? 1.5 : 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(LucideIcons.filter, size: 7.5, color: Color(0xFF94A3B8)),
              SizedBox(width: 2),
              Icon(LucideIcons.arrowUpDown, size: 7.5, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── TABLE HEADER TEXT HELPER ─────────────────────────────────

class _TableHeaderText extends StatelessWidget {
  final String text;
  const _TableHeaderText(this.text);

  @override
  Widget build(BuildContext context) {
    final isMobile = Theme.of(context).platform != TargetPlatform.macOS;
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.inter(
        fontSize: isMobile ? 10.5 : 13,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF1E293B),
        letterSpacing: 0.2,
      ),
    );
  }
}

// ─── VERIFY VENDOR INVOICE MODAL (Image 4) ────────────────────

class _VerifyVendorInvoiceDialog extends StatefulWidget {
  final VendorInvoiceItem? initialItem;
  final void Function(VendorInvoiceItem item) onSettle;

  const _VerifyVendorInvoiceDialog({
    // ignore: unused_element_parameter
    this.initialItem,
    required this.onSettle,
  });

  @override
  State<_VerifyVendorInvoiceDialog> createState() => _VerifyVendorInvoiceDialogState();
}

class _VerifyVendorInvoiceDialogState extends State<_VerifyVendorInvoiceDialog> {
  late final TextEditingController _gstinCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amountCtrl;

  String _gstRate = '18% GST';
  String _matchStatus = 'PENDING';

  @override
  void initState() {
    super.initState();
    _gstinCtrl = TextEditingController(text: widget.initialItem?.gstin ?? '27AAAA1111A1Z1');
    _nameCtrl = TextEditingController(text: widget.initialItem?.vendor ?? 'Acme Hardwares');
    _amountCtrl = TextEditingController(
      text: widget.initialItem != null ? widget.initialItem!.totalVal.toInt().toString() : '',
    );
    if (widget.initialItem != null) {
      _matchStatus = widget.initialItem!.status;
    }
  }

  @override
  void dispose() {
    _gstinCtrl.dispose();
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final gstin = _gstinCtrl.text.trim().isNotEmpty ? _gstinCtrl.text.trim() : '27AAAA1111A1Z1';
    final name = _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'Acme Hardwares';
    final total = double.tryParse(_amountCtrl.text.trim()) ?? 5000.0;

    double gstPct = 0.18;
    if (_gstRate.contains('5%')) gstPct = 0.05;
    if (_gstRate.contains('12%')) gstPct = 0.12;
    if (_gstRate.contains('28%')) gstPct = 0.28;
    if (_gstRate.contains('0%')) gstPct = 0.00;

    final gstAmt = total * gstPct;
    final halfGst = (gstAmt / 2).toStringAsFixed(2);
    final splitStr = 'C: ₹$halfGst / S: ₹$halfGst';

    final invNo = widget.initialItem?.invNo ?? 'BILL-${100000 + math.Random().nextInt(899999)}';
    final now = DateTime.now();
    final dateStr = widget.initialItem?.date ?? '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final item = VendorInvoiceItem(
      gstin: gstin,
      vendor: name,
      invNo: invNo,
      date: dateStr,
      totalVal: total,
      gstAmt: gstAmt,
      split: splitStr,
      eligibleItc: gstAmt,
      status: _matchStatus,
    );

    widget.onSettle(item);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.9;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 480,
          constraints: BoxConstraints(maxWidth: 500, maxHeight: maxHeight),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header (Image 4)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Verify Vendor Invoice',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'GSTR-2B ITC RECONCILIATION',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF64748B),
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(LucideIcons.x, size: 16, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Row 1: VENDOR GSTIN & VENDOR NAME (Image 4)
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('VENDOR GSTIN', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569), letterSpacing: 0.2)),
                          const SizedBox(height: 6),
                          _buildField(_gstinCtrl, '27AAAA1111A1Z1'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('VENDOR NAME', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569), letterSpacing: 0.2)),
                          const SizedBox(height: 6),
                          _buildField(_nameCtrl, 'Acme Hardwares'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Row 2: INVOICE TOTAL AMOUNT (INR) *
                const Text('INVOICE TOTAL AMOUNT (INR) *', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569), letterSpacing: 0.2)),
                const SizedBox(height: 6),
                _buildField(_amountCtrl, 'e.g. 5000', isNumeric: true),
                const SizedBox(height: 16),

                // Row 3: GST RATE % & MATCH GSTR-2B (Image 4)
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('GST RATE %', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569), letterSpacing: 0.2)),
                          const SizedBox(height: 6),
                          _buildDropdownContainer(
                            value: _gstRate,
                            items: ['18% GST', '5% GST', '12% GST', '28% GST', '0% Excluded'],
                            onChanged: (v) => setState(() => _gstRate = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('MATCH GSTR-2B', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569), letterSpacing: 0.2)),
                          const SizedBox(height: 6),
                          _buildDropdownContainer(
                            value: _matchStatus,
                            items: ['PENDING', 'VERIFIED', 'MATCHED', 'DISPUTED'],
                            onChanged: (v) => setState(() => _matchStatus = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Bottom button: Settle Reconciliation Status (Slate-blue in Image 4)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8B9CB2),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text(
                      'Settle Reconciliation Status',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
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

  Widget _buildField(TextEditingController ctrl, String hint, {bool isNumeric = false}) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: ctrl,
        keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
        style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: InputBorder.none,
          isDense: true,
        ),
      ),
    );
  }

  Widget _buildDropdownContainer({
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          icon: const Icon(LucideIcons.chevronDown, size: 16, color: Color(0xFF64748B)),
          items: items.map((item) {
            return DropdownMenuItem(
              value: item,
              child: Text(item, style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A))),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) onChanged(val);
          },
        ),
      ),
    );
  }
}

// ─── INVOICE QR CODE MODAL ────────────────────────────────────

class _InvoiceQrCodeDialog extends StatelessWidget {
  final Gstr1InvoiceItem item;
  final bool hasBackendQr;

  const _InvoiceQrCodeDialog({
    required this.item,
    this.hasBackendQr = false,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 420,
          constraints: const BoxConstraints(maxWidth: 440),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'e-Invoice QR Code',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(LucideIcons.x, size: 16, color: Color(0xFF64748B)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(LucideIcons.qrCode, size: 90, color: Color(0xFF0F172A)),
                      SizedBox(height: 6),
                      Text('NIC GST Verified', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF166534))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                item.invNo,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              Text(
                'IRN: 89f1a2938471bc890192837492817492019...',
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Value', style: TextStyle(fontSize: 12, color: Color(0xFF2563EB), fontWeight: FontWeight.w600)),
                    Text(_formatCurrency(item.taxableValue + item.totalGst), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF))),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Close', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── MOBILE TAB HELPER DATA ───────────────────────────────────

class _GstTabNavData {
  final String label;
  final IconData icon;
  const _GstTabNavData(this.label, this.icon);
}

class _StickyTabNavDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  _StickyTabNavDelegate({required this.child});

  @override
  double get minExtent => 42.0;
  @override
  double get maxExtent => 42.0;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _StickyTabNavDelegate oldDelegate) {
    return oldDelegate.child != child;
  }
}

// ─── GENERATE GST INVOICE MODAL ───────────────────────────────

class _GenerateGstInvoiceDialog extends ConsumerStatefulWidget {
  final Future<void> Function(Map<String, dynamic> payload) onSubmit;

  const _GenerateGstInvoiceDialog({required this.onSubmit});

  @override
  ConsumerState<_GenerateGstInvoiceDialog> createState() =>
      _GenerateGstInvoiceDialogState();
}

class _GenerateGstInvoiceDialogState
    extends ConsumerState<_GenerateGstInvoiceDialog> {
  final _customerNameCtrl = TextEditingController();
  final _customerGstinCtrl = TextEditingController();
  final _dateCtrl = TextEditingController(
    text: () {
      final now = DateTime.now();
      return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    }(),
  );
  final _itemNameCtrl = TextEditingController();
  final _hsnCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _rateCtrl = TextEditingController();
  double _gstPct = 18.0;
  bool _showQuickAddCustomer = false;
  final _quickPhoneCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _customerNameCtrl.dispose();
    _customerGstinCtrl.dispose();
    _dateCtrl.dispose();
    _itemNameCtrl.dispose();
    _hsnCtrl.dispose();
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _quickPhoneCtrl.dispose();
    super.dispose();
  }

  double get _qty => double.tryParse(_qtyCtrl.text.trim()) ?? 0.0;
  double get _rate => double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
  double get _taxable => _qty * _rate;
  double get _gstAmount => _taxable * (_gstPct / 100.0);
  double get _totalAmount => _taxable + _gstAmount;

  bool get _isInterState {
    final supplierCode = ref.read(gstStateProvider).effectiveStateCode;
    final custGstin = _customerGstinCtrl.text.trim();
    if (supplierCode.length >= 2 && custGstin.length >= 2) {
      return supplierCode.substring(0, 2) != custGstin.substring(0, 2);
    }
    return false;
  }

  Future<void> _quickAddCustomer() async {
    final name = _customerNameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Enter customer name to quick-add.');
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    try {
      await ref.read(gstStateProvider.notifier).quickAddCustomer({
        'name': name,
        if (_customerGstinCtrl.text.trim().isNotEmpty)
          'gstin': _customerGstinCtrl.text.trim(),
        if (_quickPhoneCtrl.text.trim().isNotEmpty)
          'phone': _quickPhoneCtrl.text.trim(),
      });
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _showQuickAddCustomer = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText = e.toString();
        });
      }
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final custName = _customerNameCtrl.text.trim();
    final itemName = _itemNameCtrl.text.trim();
    if (custName.isEmpty) {
      setState(() => _errorText = 'Please select or enter a customer name.');
      return;
    }
    if (itemName.isEmpty) {
      setState(() => _errorText = 'Please select or enter an item name.');
      return;
    }
    if (_qty <= 0 || _rate <= 0) {
      setState(() => _errorText = 'Quantity and rate must be greater than zero.');
      return;
    }

    final payload = <String, dynamic>{
      'customer_name': custName,
      if (_customerGstinCtrl.text.trim().isNotEmpty)
        'customer_gstin': _customerGstinCtrl.text.trim(),
      'invoice_date': _dateCtrl.text.trim(),
      'items': [
        {
          'name': itemName,
          if (_hsnCtrl.text.trim().isNotEmpty) 'hsn_code': _hsnCtrl.text.trim(),
          'quantity': _qty,
          'rate': _rate,
          'gst_percentage': _gstPct,
        },
      ],
      'total_amount': _totalAmount,
    };

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    try {
      await widget.onSubmit(payload);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gstState = ref.watch(gstStateProvider);
    final customers = gstState.customers.data;
    final products = gstState.inventory.data;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 560,
          constraints: BoxConstraints(
            maxWidth: 580,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Generate GST Invoice',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Customer (${customers.length} available)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    TextButton(
                      onPressed: () => setState(
                        () => _showQuickAddCustomer = !_showQuickAddCustomer,
                      ),
                      child: Text(
                        _showQuickAddCustomer ? 'Cancel Quick-Add' : '+ Quick-Add Customer',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if (customers.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: customers.take(6).map((c) {
                      return ActionChip(
                        label: Text(c.name, style: const TextStyle(fontSize: 11)),
                        onPressed: () => setState(() {
                          _customerNameCtrl.text = c.name;
                          _customerGstinCtrl.text = c.gstin;
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: _customerNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Customer Name *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customerGstinCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Customer GSTIN (Optional for B2C)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _dateCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Invoice Date (YYYY-MM-DD)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_showQuickAddCustomer) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _quickPhoneCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Phone (Optional)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _isSubmitting ? null : _quickAddCustomer,
                        child: const Text('Save Customer'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  'Line Item (${products.length} inventory items loaded)',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                if (products.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: products.take(6).map((p) {
                      return ActionChip(
                        label: Text(
                          '${p.name}${p.hsnCode.isNotEmpty ? ' (${p.hsnCode})' : ''}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        onPressed: () => setState(() {
                          _itemNameCtrl.text = p.name;
                          _hsnCtrl.text = p.hsnCode;
                          if (p.unitPrice > 0) {
                            _rateCtrl.text = p.unitPrice.toStringAsFixed(0);
                          }
                          if (p.gstPercentage > 0) _gstPct = p.gstPercentage;
                        }),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _itemNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Product / Service Name *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _hsnCtrl,
                        decoration: const InputDecoration(
                          labelText: 'HSN Code',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _qtyCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Qty *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _rateCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Rate (₹) *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<double>(
                        initialValue: [0.0, 5.0, 12.0, 18.0, 28.0].contains(_gstPct)
                            ? _gstPct
                            : 18.0,
                        decoration: const InputDecoration(
                          labelText: 'GST %',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [0.0, 5.0, 12.0, 18.0, 28.0]
                            .map((r) => DropdownMenuItem(value: r, child: Text('${r.toInt()}%')))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _gstPct = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Taxable: ${_formatCurrency(_taxable)}  |  ${_isInterState ? 'IGST' : 'CGST+SGST'}: ${_formatCurrency(_gstAmount)}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Total Amount: ${_formatCurrency(_totalAmount)}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorText!,
                    style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626)),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE11D48),
                        foregroundColor: Colors.white,
                      ),
                      child: Text(_isSubmitting ? 'Generating...' : 'Generate Invoice'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── E-WAY BILL MANAGEMENT MODAL ──────────────────────────────

class _EwayBillManagementDialog extends ConsumerStatefulWidget {
  final Future<void> Function(Map<String, dynamic> payload) onGenerate;

  const _EwayBillManagementDialog({required this.onGenerate});

  @override
  ConsumerState<_EwayBillManagementDialog> createState() =>
      _EwayBillManagementDialogState();
}

class _EwayBillManagementDialogState
    extends ConsumerState<_EwayBillManagementDialog> {
  final _invCtrl = TextEditingController();
  final _transporterCtrl = TextEditingController();
  final _vehicleCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _invCtrl.dispose();
    _transporterCtrl.dispose();
    _vehicleCtrl.dispose();
    _distanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final inv = _invCtrl.text.trim();
    final transporter = _transporterCtrl.text.trim();
    final vehicle = _vehicleCtrl.text.trim();
    final dist = double.tryParse(_distanceCtrl.text.trim()) ?? 0.0;
    if (inv.isEmpty || transporter.isEmpty || vehicle.isEmpty || dist <= 0) {
      setState(
        () => _errorText = 'Enter invoice number, transporter, vehicle number, and distance (> 0 km).',
      );
      return;
    }

    final payload = <String, dynamic>{
      'invoice_number': inv,
      'transporter_name': transporter,
      'vehicle_number': vehicle,
      'distance_km': dist,
    };

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    try {
      await widget.onGenerate(payload);
      if (mounted) {
        _invCtrl.clear();
        _transporterCtrl.clear();
        _vehicleCtrl.clear();
        _distanceCtrl.clear();
        setState(() => _isSubmitting = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gstState = ref.watch(gstStateProvider);
    final eways = gstState.eways.data;
    final invoices = gstState.activeSalesInvoices;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 560,
          constraints: BoxConstraints(
            maxWidth: 580,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'E-Way Bill Management',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (invoices.isNotEmpty) ...[
                  const Text(
                    'Select Invoice:',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: invoices.take(6).map((inv) {
                      return ActionChip(
                        label: Text(inv.invoiceNumber, style: const TextStyle(fontSize: 11)),
                        onPressed: () => setState(() => _invCtrl.text = inv.invoiceNumber),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _invCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Invoice Number *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _transporterCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Transporter Name *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _vehicleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Vehicle Number *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _distanceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Distance (KM) *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorText!,
                    style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626)),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(_isSubmitting ? 'Generating...' : 'Generate E-Way Bill'),
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Text(
                  'Existing E-Way Bills (${eways.length})',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (gstState.eways.isLoading && eways.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                else if (eways.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No E-Way bills generated yet.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  )
                else
                  ...eways.map(
                    (ewb) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${ewb.ewayBillNumber} • ${ewb.invoiceNumber}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${ewb.transporterName} • ${ewb.vehicleNumber} • ${ewb.distanceKm.toStringAsFixed(0)} km',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: Text(
                        ewb.status,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF166534),
                        ),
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

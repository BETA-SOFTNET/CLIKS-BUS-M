import '../../subscription/providers/subscription_provider.dart';
import '../../subscription/models/subscription_limits.dart';
import '../../subscription/widgets/subscription_access_ui.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pagination_footer.dart';
import '../../../widgets/app_ui_kit.dart';
import '../purchase_invoice/models/purchase_models.dart';
import '../purchase_invoice/providers/purchase_state_provider.dart';

// ─── Data Models ─────────────────────────────────────────────────────────────

class _PurchaseBillItem {
  final String id;
  final String poNumber;
  final String date;
  final String dueDate;
  final String supplierId;
  final String supplier;
  final String gstin;
  final String itemName;
  final int qty;
  final int receivedQty;
  final double rate;
  final double totalPayable;
  final double paidAmount;
  final double cgst;
  final double sgst;
  final double igst;
  final String warehouseName;
  final String paymentMode;
  final String paymentStatus;
  final bool supplierConfirmed;
  final String status;
  final bool isCompleted;

  _PurchaseBillItem({
    this.id = '',
    required this.poNumber,
    required this.date,
    required this.dueDate,
    this.supplierId = '',
    required this.supplier,
    required this.gstin,
    required this.itemName,
    required this.qty,
    this.receivedQty = 0,
    required this.rate,
    required this.totalPayable,
    this.paidAmount = 0.0,
    required this.cgst,
    required this.sgst,
    this.igst = 0.0,
    this.warehouseName = '',
    this.paymentMode = '',
    this.paymentStatus = 'pending',
    this.supplierConfirmed = false,
    required this.status,
    this.isCompleted = false,
  });

  double get outstandingAmount =>
      (totalPayable - paidAmount) > 0 ? (totalPayable - paidAmount) : 0.0;
}

class _PurchaseReturnItem {
  final String refId;
  final String originalBill;
  final String supplier;
  final String itemName;
  final int returnedQty;
  final double refundAmount;
  final String status;
  final String returnDate;

  _PurchaseReturnItem({
    required this.refId,
    this.originalBill = '',
    required this.supplier,
    required this.itemName,
    required this.returnedQty,
    required this.refundAmount,
    required this.status,
    this.returnDate = '',
  });
}

String _formatIndianCurrencyAmount(double amount) {
  if (amount == 0) return '₹0';
  final isNegative = amount < 0;
  final absAmount = amount.abs().round();
  final str = absAmount.toString();
  if (str.length <= 3) {
    return '${isNegative ? "-₹" : "₹"}$str';
  }
  final lastThree = str.substring(str.length - 3);
  final rest = str.substring(0, str.length - 3);
  final formattedRest = rest.replaceAllMapped(
    RegExp(r'\B(?=(\d{2})+(?!\d))'),
    (match) => ',',
  );
  return '${isNegative ? "-₹" : "₹"}$formattedRest,$lastThree';
}

class _ProductRowData {
  String productName;
  String sku;
  final TextEditingController costController;
  final TextEditingController qtyController;
  final TextEditingController discountController;
  String gst;

  _ProductRowData({
    this.productName = '-- Select Product --',
    this.sku = 'IPH-15',
    String cost = '0',
    String qty = '1',
    String discount = '0',
    this.gst = '18%',
  })  : costController = TextEditingController(text: cost),
        qtyController = TextEditingController(text: qty),
        discountController = TextEditingController(text: discount);

  String get cost => costController.text;
  set cost(String val) => costController.text = val;

  String get qty => qtyController.text;
  set qty(String val) => qtyController.text = val;

  String get discount => discountController.text;
  set discount(String val) => discountController.text = val;

  double get numericCost => double.tryParse(costController.text) ?? 0.0;
  int get numericQty => int.tryParse(qtyController.text) ?? 1;
  double get numericDiscount => double.tryParse(discountController.text) ?? 0.0;
  double get gstRate {
    final clean = gst.replaceAll('%', '').trim();
    return (double.tryParse(clean) ?? 18.0) / 100.0;
  }

  double get subtotal => numericQty * numericCost;
  double get discountAmount => subtotal * (numericDiscount / 100.0);
  double get taxableAmount => subtotal - discountAmount;
  double get gstAmount => taxableAmount * gstRate;
  double get total => taxableAmount + gstAmount;

  void dispose() {
    costController.dispose();
    qtyController.dispose();
    discountController.dispose();
  }
}

// ─── Main Page ───────────────────────────────────────────────────────────────

class PurchaseInvoicePage extends ConsumerStatefulWidget {
  const PurchaseInvoicePage({super.key});

  @override
  ConsumerState<PurchaseInvoicePage> createState() => _PurchaseInvoicePageState();
}

class _PurchaseInvoicePageState extends ConsumerState<PurchaseInvoicePage> {
  int _activeTab = 0;

  // Search & Filter state
  final TextEditingController _poSearchController = TextEditingController();
  final TextEditingController _billSearchController = TextEditingController();
  final TextEditingController _returnSearchController = TextEditingController();

  DateTime? _poFilterDate;
  String _poFilterStatus = 'All Status';

  int _incomingPage = 0;
  int _poPage = 0;
  int _billPage = 0;
  int _returnPage = 0;

  _PurchaseBillItem _mapOrderToBillItem(PurchaseOrderModel m) {
    final firstUnitPrice = m.items.isNotEmpty ? m.items.first.unitPrice : m.grandTotal;
    return _PurchaseBillItem(
      id: m.id,
      poNumber: m.purchaseNumber,
      date: m.purchaseDate,
      dueDate: m.dueDate,
      supplierId: m.supplierId,
      supplier: m.supplierName,
      gstin: m.supplierGstin,
      itemName: m.primaryItemSummary,
      qty: m.totalOrderedQuantity > 0 ? m.totalOrderedQuantity : 1,
      receivedQty: m.totalReceivedQuantity,
      rate: firstUnitPrice,
      totalPayable: m.grandTotal,
      paidAmount: m.paidAmount,
      cgst: m.cgst,
      sgst: m.sgst,
      igst: m.igst,
      warehouseName: m.warehouseName,
      paymentMode: m.paymentMode,
      paymentStatus: m.paymentStatus,
      supplierConfirmed: m.supplierConfirmed,
      status: m.status,
      isCompleted: m.isCompleted,
    );
  }

  List<_PurchaseBillItem> get _purchaseBills =>
      ref.read(purchaseStateProvider).purchaseBills.map(_mapOrderToBillItem).toList();

  List<_PurchaseReturnItem> get _purchaseReturns => ref
      .read(purchaseStateProvider)
      .returns
      .data
      .map(
        (r) => _PurchaseReturnItem(
          refId: r.returnNumber,
          originalBill: r.originalPurchaseNumber,
          supplier: r.supplierName,
          itemName: r.itemName,
          returnedQty: r.returnedQuantity,
          refundAmount: r.refundAmount,
          status: r.status,
          returnDate: r.returnDate,
        ),
      )
      .toList();

  List<_PurchaseBillItem> get _purchaseOrders =>
      ref.read(purchaseStateProvider).purchaseOrders.map(_mapOrderToBillItem).toList();

  List<Map<String, dynamic>> get _incomingOrders => ref
      .read(purchaseStateProvider)
      .incomingOrders
      .map(
        (m) => <String, dynamic>{
          'id': m.id,
          'poNumber': m.purchaseNumber,
          'date': m.purchaseDate,
          'buyer': m.buyerName.isNotEmpty ? m.buyerName : m.supplierName,
          'buyerEmail': m.buyerEmail.isNotEmpty ? m.buyerEmail : m.supplierEmail,
          'supplier': m.supplierName,
          'items': m.items
              .map((i) => <String, dynamic>{
                    'name': i.name,
                    'qty': i.quantity,
                    'unit': 'pcs',
                    'price': i.unitPrice,
                  })
              .toList(),
          'amount': m.grandTotal,
          'advance': m.advanceAmount,
          'status': m.status,
          'supplierConfirmed': m.supplierConfirmed,
        },
      )
      .toList();

  @override
  void initState() {
    super.initState();
    if (ref.read(currentSubscriptionLimitsProvider).valueOrNull?.tier == BusinessTier.starter) {
      _activeTab = 2;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(purchaseStateProvider.notifier).initializeIfNeeded();
      }
    });
  }

  @override
  void dispose() {
    _poSearchController.dispose();
    _billSearchController.dispose();
    _returnSearchController.dispose();
    super.dispose();
  }

  // ─── Helpers to format numbers ─────────────────────────────────────────────

  String _formatIndianCurrency(double amount) {
    if (amount == 0) return '₹0';
    final isNegative = amount < 0;
    final absAmount = amount.abs().round();
    final str = absAmount.toString();
    if (str.length <= 3) {
      return '${isNegative ? "-₹" : "₹"}$str';
    }
    final lastThree = str.substring(str.length - 3);
    final rest = str.substring(0, str.length - 3);
    final formattedRest = rest.replaceAllMapped(
      RegExp(r'\B(?=(\d{2})+(?!\d))'),
      (match) => ',',
    );
    return '${isNegative ? "-₹" : "₹"}$formattedRest,$lastThree';
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(purchaseStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 900;
    final isDesktop = !isMobile || screenWidth >= 900 || AppColors.isDesktopPlatform(context);

    if (isDesktop) {
      return _buildDesktopView(screenWidth, isMobile);
    }

    // ─── MOBILE OS REDESIGNED VIEW (Matching Reports / Barcode / Marketing) ───
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      floatingActionButton: isMobile
          ? Padding(
              padding: const EdgeInsets.only(bottom: 76),
              child: _ExpandableFab(
                onNewPO: _showNewPODialog,
                onNewBill: _showNewPurchaseBillDialog,
                onReturn: _showPurchaseReturnDialog,
              ),
            )
          : null,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ─── HERO SUMMARY CARD (Accounting/Reports Style Header) ───
          SliverToBoxAdapter(
            child: _buildHeroSummary(isMobile)
                .animate()
                .fadeIn(duration: 400.ms)
                .slideY(begin: -0.05, end: 0),
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 6),
          ),

          // ─── STICKY TAB NAVIGATION BAR ───
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyTabNavDelegate(
              height: 46,
              child: Container(
                color: const Color(0xFFF8F9FB),
                child: _buildMobileTabNav(),
              ),
            ),
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 8),
          ),

          // ─── MAIN CONTENT CONTAINER (Tables & Lists) ───
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              14,
              0,
              14,
              isMobile ? 140 : 40,
            ),
            sliver: SliverToBoxAdapter(
              child: _buildActiveTabContent(screenWidth),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DESKTOP VIEW (Preserved strictly for macOS)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildDesktopView(double screenWidth, bool isMobile) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      floatingActionButton: isMobile
          ? Padding(
              padding: const EdgeInsets.only(bottom: 70),
              child: _ExpandableFab(
                onNewPO: _showNewPODialog,
                onNewBill: _showNewPurchaseBillDialog,
                onReturn: _showPurchaseReturnDialog,
              ),
            )
          : null,
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isMobile ? 14 : 24,
            isMobile ? 12 : 20,
            isMobile ? 14 : 24,
            isMobile ? 120 : 40,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. TOP HEADER (Purchases Hub + Action Buttons)
              _buildHeader(isMobile),

              const SizedBox(height: 18),

              // 2. METRIC STAT CARDS (4 cards in responsive grid/row)
              _buildMetricCards(screenWidth),

              const SizedBox(height: 20),

              // 3. SEGMENTED NAVIGATION TABS
              _buildSegmentedTabs(isMobile),

              const SizedBox(height: 14),

              // 4. MAIN CONTENT CONTAINER (Tables & Lists)
              _buildActiveTabContent(screenWidth),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // MOBILE HERO SUMMARY CARD (Matching Reports / Barcode / Marketing)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildHeroSummary(bool isMobile) {
    return Container(
      margin: EdgeInsets.fromLTRB(isMobile ? 14 : 24, isMobile ? 12 : 16, isMobile ? 14 : 24, 0),
      padding: EdgeInsets.all(isMobile ? 14 : 20),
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
          // Title Header & Status Badge Row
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
                      child: const Icon(LucideIcons.shoppingBag, color: Colors.white, size: 14),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'PURCHASES & PROCUREMENT',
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
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.activity, size: 13, color: Colors.greenAccent.shade100),
                    const SizedBox(width: 4),
                    Text(
                      'LIVE SYNC',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.greenAccent.shade100,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            'Purchase Invoices & Orders',
            style: TextStyle(
              fontSize: isMobile ? 16 : 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.3,
            ),
          ),

          const SizedBox(height: 12),

          // Action Buttons row inside Hero card
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showNewPODialog,
                  icon: const Icon(LucideIcons.plus, size: 12, color: Colors.white),
                  label: const Text(
                    '+ New PO',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showNewPurchaseBillDialog,
                  icon: const Icon(LucideIcons.plus, size: 12, color: Colors.white),
                  label: const Text(
                    '+ New Bill',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showPurchaseReturnDialog,
                  icon: const Icon(LucideIcons.rotateCcw, size: 12, color: Colors.white),
                  label: const Text(
                    '+ Return',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 4 Stat Chips inside hero card (live API data)
          Builder(
            builder: (context) {
              final pState = ref.read(purchaseStateProvider);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildHeroChip('OUTWARD PROCUREMENT', _formatIndianCurrency(pState.outwardProcurement), isMobile),
                    const SizedBox(width: 8),
                    _buildHeroChip('ACTIVE PO CYCLES', '${pState.activePoCycles}', isMobile),
                    const SizedBox(width: 8),
                    _buildHeroChip('CLAIMABLE ITC', _formatIndianCurrency(pState.claimableItc), isMobile),
                    const SizedBox(width: 8),
                    _buildHeroChip('REFUND ADJUSTMENTS', _formatIndianCurrency(pState.refundAdjustments), isMobile),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeroChip(String label, String value, bool isMobile) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 12, vertical: isMobile ? 8 : 10),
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
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: isMobile ? 13 : 15,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // MOBILE STICKY TAB NAVIGATION (Matching Reports / Barcode / Marketing)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildMobileTabNav() {
    final incomingCount = _incomingOrders.length;
    final tabs = [
      (label: 'Purchase Orders (PO)', icon: LucideIcons.shoppingCart),
      (label: 'Incoming Orders (Supplier) ($incomingCount)', icon: LucideIcons.packageCheck),
      (label: 'Purchase Bills & Invoices', icon: LucideIcons.fileText),
      (label: 'Purchase Returns (Suppliers)', icon: LucideIcons.rotateCcw),
    ];

    return SizedBox(
      height: 46,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: List.generate(tabs.length, (index) {
            final isSelected = _activeTab == index;
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: GestureDetector(
                onTap: () => setState(() => _activeTab = index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFF166534) : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected ? const Color(0xFF166534) : const Color(0xFFE5E7EB),
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: const Color(0xFF166534).withValues(alpha: 0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : [],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tabs[index].icon,
                        size: 13,
                        color: isSelected ? Colors.white : const Color(0xFF6B7280),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        tabs[index].label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected ? Colors.white : const Color(0xFF374151),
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
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 1. HEADER ROW
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildHeader(bool isMobile) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildHubIcon(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Purchases Hub',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Manage vendor procurement cycles, GST input tax credits, multi-warehouse receiving, and purchase returns.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildHeaderActionBtn(
                label: '+ New PO',
                icon: LucideIcons.plus,
                color: const Color(0xFFE11D48),
                borderColor: const Color(0xFFFECDD3),
                onTap: _showNewPODialog,
              ),
              _buildHeaderActionBtn(
                label: '+ New Purchase Bill',
                icon: LucideIcons.plus,
                color: const Color(0xFF2563EB),
                borderColor: const Color(0xFFBFDBFE),
                onTap: _showNewPurchaseBillDialog,
              ),
              _buildHeaderActionBtn(
                label: '+ Purchase Return',
                icon: LucideIcons.plus,
                color: const Color(0xFF7C3AED),
                borderColor: const Color(0xFFDDD6FE),
                onTap: _showPurchaseReturnDialog,
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildHubIcon(),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Purchases Hub',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Manage vendor procurement cycles, GST input tax credits, multi-warehouse receiving, and purchase returns.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildHeaderActionBtn(
              label: 'Request Stock',
              icon: LucideIcons.arrowLeftRight,
              color: const Color(0xFF334155),
              borderColor: const Color(0xFFE2E8F0),
              onTap: _openStockRequisitionModal,
            ),
            _buildHeaderActionBtn(
              label: 'Download Purchases (CSV)',
              icon: LucideIcons.download,
              color: const Color(0xFF2563EB),
              borderColor: const Color(0xFFBFDBFE),
              onTap: () async {
                try {
                  final csv = await ref.read(purchaseStateProvider.notifier).exportPurchases();
                  if (!mounted) return;
                  AppSnackbar.show(
                    context,
                    csv.isNotEmpty
                        ? 'Purchases CSV exported (${csv.length} bytes).'
                        : 'Purchases CSV export completed.',
                    type: SnackType.success,
                  );
                } catch (e) {
                  if (!mounted) return;
                  AppSnackbar.show(context, 'Export failed: $e', type: SnackType.error);
                }
              },
            ),
            _buildHeaderActionBtn(
              label: '+ New PO',
              icon: LucideIcons.plus,
              color: const Color(0xFF0F172A),
              borderColor: const Color(0xFFE2E8F0),
              onTap: _showNewPODialog,
            ),
            ElevatedButton.icon(
              onPressed: _showNewPurchaseBillDialog,
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text('New Purchase Bill', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHubIcon() {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: const Color(0xFF15803D),
        borderRadius: BorderRadius.circular(13),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE11D48).withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const Center(
        child: Icon(
          LucideIcons.shoppingBag,
          color: Colors.white,
          size: 22,
        ),
      ),
    );
  }

  Widget _buildHeaderActionBtn({
    required String label,
    required IconData icon,
    required Color color,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(
                label.replaceFirst('+ ', ''),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 2. METRIC STAT CARDS
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildMetricCards(double screenWidth) {
    final pState = ref.read(purchaseStateProvider);
    final card1 = _buildSingleMetricCard(
      title: 'OUTWARD PROCUREMENT (AT COST)',
      value: _formatIndianCurrency(pState.outwardProcurement),
      icon: LucideIcons.trendingUp,
      iconColor: const Color(0xFFE11D48),
      iconBg: const Color(0xFFFFE4E6),
    );

    final card2 = _buildSingleMetricCard(
      title: 'ACTIVE PO CYCLES',
      value: '${pState.activePoCycles}',
      icon: LucideIcons.shoppingCart,
      iconColor: const Color(0xFF2563EB),
      iconBg: const Color(0xFFDBEAFE),
    );

    final card3 = _buildSingleMetricCard(
      title: 'CLAIMABLE INPUT TAX CREDIT (ITC)',
      value: _formatIndianCurrency(pState.claimableItc),
      icon: LucideIcons.percent,
      iconColor: const Color(0xFF7C3AED),
      iconBg: const Color(0xFFF3E8FF),
    );

    final card4 = _buildSingleMetricCard(
      title: 'REFUND ADJUSTMENTS',
      value: _formatIndianCurrency(pState.refundAdjustments),
      icon: LucideIcons.refreshCw,
      iconColor: const Color(0xFF16A34A),
      iconBg: const Color(0xFFDCFCE7),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        // Desktop: 4 in a horizontal row
        if (width >= 1050) {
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
        }

        // Tablet: 2x2 grid
        if (width >= 620) {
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

        // Mobile: 2x2 compact grid with FittedBox to prevent any overflow
        return Column(
          children: [
            Row(
              children: [
                Expanded(child: card1),
                const SizedBox(width: 10),
                Expanded(child: card2),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: card3),
                const SizedBox(width: 10),
                Expanded(child: card4),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildSingleMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 7),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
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
              borderRadius: BorderRadius.circular(11),
            ),
            child: Center(
              child: Icon(icon, size: 18, color: iconColor),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 3. SEGMENTED NAVIGATION TABS
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildSegmentedTabs(bool isMobile) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildTabPill(
            index: 0,
            label: 'Purchase Orders (PO)',
            icon: LucideIcons.shoppingCart,
            activeColor: const Color(0xFF15803D),
          ),
          const SizedBox(width: 8),
          _buildTabPill(
            index: 1,
            label: 'Incoming Orders (Supplier) (${_incomingOrders.length})',
            icon: LucideIcons.packageCheck,
            activeColor: const Color(0xFF15803D),
          ),
          const SizedBox(width: 8),
          _buildTabPill(
            index: 2,
            label: 'Purchase Bills & Invoices',
            icon: LucideIcons.fileText,
            activeColor: const Color(0xFF2563EB),
          ),
          const SizedBox(width: 8),
          _buildTabPill(
            index: 3,
            label: 'Purchase Returns (Suppliers)',
            icon: LucideIcons.rotateCcw,
            activeColor: const Color(0xFF059669),
          ),
        ],
      ),
    );
  }

  Widget _buildTabPill({
    required int index,
    required String label,
    required IconData icon,
    required Color activeColor,
  }) {
    final isActive = _activeTab == index;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _activeTab = index),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? activeColor : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? activeColor : const Color(0xFFE2E8F0),
              width: 1.2,
            ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: isActive ? Colors.white : const Color(0xFF64748B),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                  color: isActive ? Colors.white : const Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 4. MAIN ACTIVE TAB CONTENT
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildActiveTabContent(double screenWidth) {
    final incomingBanner = Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 640;
          final infoRow = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(LucideIcons.package, size: 18, color: Color(0xFF15803D)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'You have ${_incomingOrders.length} incoming Purchase Orders from connected buyers awaiting review!',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF065F46)),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Confirm incoming orders to notify the buyer and enable goods delivery.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF047857)),
                    ),
                  ],
                ),
              ),
            ],
          );
          final reviewBtn = ElevatedButton(
            onPressed: () => setState(() => _activeTab = 1),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF14532D),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('Review & Confirm (${_incomingOrders.length}) →', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          );
          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                infoRow,
                const SizedBox(height: 10),
                reviewBtn,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: infoRow),
              const SizedBox(width: 12),
              reviewBtn,
            ],
          );
        },
      ),
    );

    if (_activeTab != 2) {
      return SubscriptionFeatureGate(
        minimum: BusinessTier.micro,
        builder: (_) => _buildPurchaseTab(screenWidth, incomingBanner),
      );
    }
    return _buildPurchaseBillsTab(screenWidth);
  }

  Widget _buildPurchaseTab(double screenWidth, Widget incomingBanner) {
    switch (_activeTab) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            incomingBanner,
            _buildPurchaseOrdersTab(screenWidth),
          ],
        );
      case 1:
        return _buildIncomingOrdersTab(screenWidth);
      case 2:
        return _buildPurchaseBillsTab(screenWidth);
      case 3:
        return _buildPurchaseReturnsTab(screenWidth);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildIncomingOrdersTab(double screenWidth) {
    final isMobile = screenWidth < 768 && !AppColors.isDesktopPlatform(context);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Incoming Orders from Buyers',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                ),
                SizedBox(height: 3),
                Text(
                  'Review and confirm purchase orders sent to you by registered business buyers.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          if (isMobile)
            ...paginateItems(_incomingOrders, _incomingPage).map((order) {
              final items = (order['items'] as List).cast<Map<String, dynamic>>();
              final isConfirmed = (order['supplierConfirmed'] == true) ||
                  order['status'].toString().toLowerCase().contains('confirm');
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${order['poNumber']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isConfirmed ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${order['status']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isConfirmed ? const Color(0xFF15803D) : const Color(0xFFB45309),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${order['buyer']} (${order['buyerEmail']})', style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
                    const SizedBox(height: 6),
                    Text(
                      items.isEmpty
                          ? 'Itemized Order'
                          : items.map((i) => '${i['name']} (${i['qty']} ${i['unit']})').join(', '),
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _formatIndianCurrency((order['amount'] as num).toDouble()),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () => _openSupplierOrderConfirmationModal(order),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isConfirmed ? Colors.white : const Color(0xFF15803D),
                            foregroundColor: isConfirmed ? const Color(0xFF0F172A) : Colors.white,
                            side: isConfirmed ? const BorderSide(color: Color(0xFFCBD5E1)) : null,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: Text(
                            isConfirmed ? 'Review Details' : 'Review & Confirm',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            })
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final tableWidth = math.max(constraints.maxWidth, 980.0);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF8FAFC),
                            border: Border(
                              top: BorderSide(color: Color(0xFFE5E7EB)),
                              bottom: BorderSide(color: Color(0xFFE5E7EB)),
                            ),
                          ),
                          child: const Row(
                            children: [
                              Expanded(flex: 16, child: Text('PO DETAILS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                              Expanded(flex: 22, child: Text('BUYER / CLIENT', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                              Expanded(flex: 20, child: Text('ITEMS ORDERED', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                              Expanded(flex: 14, child: Text('AMOUNT', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                              Expanded(flex: 16, child: Text('STATUS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                              Expanded(flex: 16, child: Text('ACTIONS', textAlign: TextAlign.right, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                            ],
                          ),
                        ),
                        ...paginateItems(_incomingOrders, _incomingPage).map((order) {
                          final items = (order['items'] as List).cast<Map<String, dynamic>>();
                          final adv = (order['advance'] as num?)?.toDouble() ?? 0.0;
                          final isConfirmed = (order['supplierConfirmed'] == true) ||
                              order['status'].toString().toLowerCase().contains('confirm');
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 16,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${order['poNumber']}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                      const SizedBox(height: 2),
                                      Text('Date: ${order['date']}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 22,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${order['buyer']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                                      const SizedBox(height: 2),
                                      Text('${order['buyerEmail']}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 20,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: items.take(2).map((i) {
                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 4),
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${i['name']} • Qty: ${i['qty']} ${i['unit']}',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                                Expanded(
                                  flex: 14,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _formatIndianCurrency((order['amount'] as num).toDouble()),
                                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                      ),
                                      if (adv > 0)
                                        Text(
                                          'Adv: ${_formatIndianCurrency(adv)}',
                                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF15803D)),
                                        ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: isConfirmed ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${order['status']}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: isConfirmed ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: ElevatedButton(
                                      onPressed: () => _openSupplierOrderConfirmationModal(order),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isConfirmed ? Colors.white : const Color(0xFF15803D),
                                        foregroundColor: isConfirmed ? const Color(0xFF0F172A) : Colors.white,
                                        side: isConfirmed ? const BorderSide(color: Color(0xFFCBD5E1)) : null,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      child: Text(
                                        isConfirmed ? 'Review Details' : 'Review & Confirm',
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                      ),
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
          if (_incomingOrders.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: PaginationFooter(
                totalItems: _incomingOrders.length,
                currentPage: _incomingPage,
                itemLabel: 'incoming orders',
                onPageChanged: (p) => setState(() => _incomingPage = p),
              ),
            ),
        ],
      ),
    );
  }

  void _openReceiveGoodsModal(_PurchaseBillItem po) {
    ref.read(purchaseStateProvider.notifier).ensureFormDependencies();
    final remainingQty = (po.qty - po.receivedQty) > 0 ? (po.qty - po.receivedQty) : po.qty;
    final qtyCtrl = TextEditingController(text: '$remainingQty');
    final warehouses = ref.read(purchaseStateProvider).warehouses.data;
    final warehouseNames = warehouses.map((w) => w.name).where((n) => n.isNotEmpty).toList();
    if (po.warehouseName.isNotEmpty && !warehouseNames.contains(po.warehouseName)) {
      warehouseNames.insert(0, po.warehouseName);
    }
    String selectedWarehouse = warehouseNames.isNotEmpty ? warehouseNames.first : '';
    bool submitting = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final liveWarehouses = ref.read(purchaseStateProvider).warehouses.data;
            final options = <String>{
              ...liveWarehouses.map((w) => w.name).where((n) => n.isNotEmpty),
              if (po.warehouseName.isNotEmpty) po.warehouseName,
            }.toList();
            if (selectedWarehouse.isEmpty && options.isNotEmpty) {
              selectedWarehouse = options.first;
            }
            final recQty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(LucideIcons.packageCheck, size: 18, color: Color(0xFF15803D)),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Receive Goods & Warehouse Assignment',
                                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Confirm stock arrival and select destination godown/warehouse.',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(LucideIcons.x, size: 17, color: Color(0xFF64748B)),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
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
                                  const Text('Purchase Order #', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                                  const SizedBox(height: 2),
                                  Text(po.poNumber, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF15803D))),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Supplier Name', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                                  const SizedBox(height: 2),
                                  Text(po.supplier, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'Item Details to Receive',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Total Received: $recQty / ${po.qty} Units',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                              decoration: const BoxDecoration(
                                color: Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                              ),
                              child: const Row(
                                children: [
                                  Expanded(flex: 2, child: Text('Product', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                                  Expanded(flex: 2, child: Text('Ordered Qty', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                                  Expanded(flex: 2, child: Text('Receiving Qty', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                                  Expanded(flex: 1, child: Text('Price', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(flex: 2, child: Text(po.itemName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                                  Expanded(flex: 2, child: Text('${po.qty} pcs', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                                  Expanded(
                                    flex: 2,
                                    child: SizedBox(
                                      height: 34,
                                      child: TextField(
                                        controller: qtyCtrl,
                                        textAlign: TextAlign.center,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setModalState(() {}),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(vertical: 6),
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF86EFAC))),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 1,
                                    child: Text(
                                      _formatIndianCurrency(po.rate),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text('Select Target Warehouse / Godown *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: options.contains(selectedWarehouse) ? selectedWarehouse : null,
                        isExpanded: true,
                        hint: const Text('-- Select Warehouse --', style: TextStyle(fontSize: 12.5)),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                        ),
                        items: options
                            .map((w) => DropdownMenuItem(value: w, child: Text(w, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => selectedWarehouse = v);
                        },
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: submitting ? null : () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF334155),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                            child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            onPressed: submitting
                                ? null
                                : () async {
                                    if (recQty <= 0 || recQty > remainingQty) {
                                      AppSnackbar.show(
                                        context,
                                        'Receiving quantity must be between 1 and $remainingQty.',
                                        type: SnackType.error,
                                      );
                                      return;
                                    }
                                    if (selectedWarehouse.isEmpty) {
                                      AppSnackbar.show(
                                        context,
                                        'Please select a destination warehouse.',
                                        type: SnackType.error,
                                      );
                                      return;
                                    }
                                    if (po.id.isEmpty) {
                                      AppSnackbar.show(
                                        context,
                                        'Purchase ID is missing.',
                                        type: SnackType.error,
                                      );
                                      return;
                                    }
                                    setModalState(() => submitting = true);
                                    try {
                                      final matchedWh = liveWarehouses
                                          .where((w) => w.name == selectedWarehouse)
                                          .firstOrNull;
                                      await ref.read(purchaseStateProvider.notifier).receiveGoods(
                                        purchaseId: po.id,
                                        payload: {
                                          'received_quantity': recQty,
                                          'warehouse_id': matchedWh?.id.isNotEmpty == true
                                              ? matchedWh!.id
                                              : selectedWarehouse,
                                          'warehouse_name': selectedWarehouse,
                                        },
                                      );
                                      if (!ctx.mounted) return;
                                      Navigator.pop(ctx);
                                      if (!mounted) return;
                                      AppSnackbar.show(
                                        this.context,
                                        'Received $recQty units for ${po.poNumber} into $selectedWarehouse.',
                                        type: SnackType.success,
                                      );
                                    } catch (e) {
                                      if (mounted) {
                                        setModalState(() => submitting = false);
                                        AppSnackbar.show(this.context, 'Receive failed: $e', type: SnackType.error);
                                      }
                                    }
                                  },
                            icon: const Icon(LucideIcons.circleCheck, size: 15),
                            label: Text(
                              submitting ? 'Submitting...' : 'Submit & Receive Goods',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF14532D),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openSupplierOrderConfirmationModal(Map<String, dynamic> order) {
    String selectedResponse = 'Confirm Order';
    final items = (order['items'] as List).cast<Map<String, dynamic>>();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Dialog(
              backgroundColor: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      color: const Color(0xFF1D4ED8),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.globe, size: 18, color: Colors.white),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Cliks Website — Supplier Order Confirmation',
                                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Colors.white),
                                ),
                                Text(
                                  'Supplier View for Purchase Request #${order['poNumber']}',
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFFDBEAFE)),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(LucideIcons.x, size: 17, color: Colors.white),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFBFDBFE)),
                              ),
                              child: const Row(
                                children: [
                                  Icon(LucideIcons.info, size: 16, color: Color(0xFF1D4ED8)),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'THIS DEALER HAS REQUESTED THESE PRODUCTS FROM YOU.',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF1E3A8A)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Wrap(
                                spacing: 24,
                                runSpacing: 8,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('DEALER / BUSINESS NAME', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                                      Text('${order['buyer']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('SUPPLIER NAME', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                                      Text('${order['supplier']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('ORDER DATE', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                                      Text('${order['date']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text('SELECT SUPPLIER RESPONSE OPTION', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                'Confirm Order',
                                'Less Qty Available',
                                'Product Not Available',
                                'Available Later',
                              ].map((opt) {
                                final active = selectedResponse == opt;
                                return ChoiceChip(
                                  label: Text(opt, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                  selected: active,
                                  selectedColor: const Color(0xFFDCFCE7),
                                  onSelected: (_) => setModalState(() => selectedResponse = opt),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 14),
                            const Text('REQUESTED PRODUCTS & QUANTITIES', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
                                    ),
                                    child: const Row(
                                      children: [
                                        Expanded(flex: 3, child: Text('Product Name', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                                        Expanded(flex: 2, child: Text('Requested Qty', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                                        Expanded(flex: 2, child: Text('Available Qty', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                                        Expanded(flex: 1, child: Text('Unit', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                                        Expanded(flex: 2, child: Text('Unit Price', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                                      ],
                                    ),
                                  ),
                                  ...items.map((item) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      decoration: const BoxDecoration(
                                        border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(flex: 3, child: Text('${item['name']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                                          Expanded(flex: 2, child: Text('${item['qty']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF2563EB)))),
                                          Expanded(flex: 2, child: Text('${item['qty']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D)))),
                                          Expanded(flex: 1, child: Text('${item['unit']}', style: const TextStyle(fontSize: 12))),
                                          Expanded(flex: 2, child: Text('₹${(item['price'] as num).toStringAsFixed(0)}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 10,
                              children: [
                                const Text(
                                  'Status: PENDING SUPPLIER CONFIRMATION',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFB45309)),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final orderId = (order['id'] ?? '').toString().trim();
                                    if (orderId.isEmpty) {
                                      AppSnackbar.show(context, 'Order ID is missing.', type: SnackType.error);
                                      return;
                                    }
                                    final isReject = selectedResponse.toLowerCase().contains('not available');
                                    try {
                                      await ref.read(purchaseStateProvider.notifier).supplierConfirm(
                                            purchaseId: orderId,
                                            payload: {
                                              'confirmed': !isReject,
                                              'response': selectedResponse,
                                              'status': isReject ? 'Rejected' : 'Confirmed by You',
                                            },
                                          );
                                      if (!ctx.mounted) return;
                                      Navigator.pop(ctx);
                                      if (!mounted) return;
                                      AppSnackbar.show(
                                        this.context,
                                        'Updated order ${order['poNumber']} ($selectedResponse).',
                                        type: SnackType.success,
                                      );
                                    } catch (e) {
                                      if (!mounted) return;
                                      AppSnackbar.show(this.context, 'Action failed: $e', type: SnackType.error);
                                    }
                                  },
                                  icon: const Icon(LucideIcons.circleCheck, size: 15),
                                  label: const Text('CONFIRM ORDER', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF16A34A),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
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

  // ───────────────────────────────────────────────────────────────────────────
  // TAB 0: PURCHASE ORDERS (PO) - Image 1
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildPurchaseOrdersTab(double screenWidth) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1.0),
        boxShadow: const [],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Filter Bar inside Card (Image 1)
          Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 750;

                final searchField = SizedBox(
                  height: 42,
                  child: TextField(
                    controller: _poSearchController,
                    onChanged: (v) => setState(() {}),
                    style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      hintText: 'Search suppliers or order numbers',
                      hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                      prefixIcon: const Icon(LucideIcons.search, size: 16, color: Color(0xFF94A3B8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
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
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE11D48), width: 1.5),
                      ),
                    ),
                  ),
                );

                final dateBtn = InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _poFilterDate ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) {
                      setState(() => _poFilterDate = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _poFilterDate != null
                              ? '${_poFilterDate!.day.toString().padLeft(2, '0')}/${_poFilterDate!.month.toString().padLeft(2, '0')}/${_poFilterDate!.year}'
                              : 'dd/mm/yyyy',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _poFilterDate != null ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(LucideIcons.calendar, size: 15, color: Color(0xFF64748B)),
                      ],
                    ),
                  ),
                );

                final statusDropdown = Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _poFilterStatus,
                      icon: const Icon(LucideIcons.chevronDown, size: 14, color: Color(0xFF64748B)),
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
                      items: const [
                        DropdownMenuItem(value: 'All Status', child: Text('All Status')),
                        DropdownMenuItem(value: 'Confirmed', child: Text('Confirmed')),
                        DropdownMenuItem(value: 'Completed', child: Text('Completed')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _poFilterStatus = v);
                      },
                    ),
                  ),
                );

                final filterBtn = Container(
                  height: 42,
                  width: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: IconButton(
                    onPressed: () {
                      setState(() {
                        _poFilterDate = null;
                        _poFilterStatus = 'All Status';
                        _poSearchController.clear();
                      });
                    },
                    tooltip: 'Reset Filters',
                    icon: const Icon(LucideIcons.filter, size: 15, color: Color(0xFF64748B)),
                  ),
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [dateBtn, statusDropdown, filterBtn],
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: searchField),
                    const SizedBox(width: 12),
                    dateBtn,
                    const SizedBox(width: 8),
                    statusDropdown,
                    const SizedBox(width: 8),
                    filterBtn,
                  ],
                );
              },
            ),
          ),

          // Table Structure (guaranteed NO horizontal overflow via SingleChildScrollView)
          if (screenWidth < 768 && !AppColors.isDesktopPlatform(context))
            _buildMobilePoCardList(paginateItems(_purchaseOrders, _poPage))
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final tableWidth = math.max(constraints.maxWidth, 1020.0);

                return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: tableWidth,
                  child: Column(
                    children: [
                      // Table Header
                      _buildPoTableHeader(),

                      // Table Rows / Empty State
                      if (_purchaseOrders.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFFF1F2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(LucideIcons.shoppingBag, size: 32, color: Color(0xFFE11D48)),
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'No active purchase orders found',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Create a new purchase order cycle with vendor terms to get started.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: _showNewPODialog,
                                  icon: const Icon(LucideIcons.plus, size: 14),
                                  label: const Text('Create Purchase Order', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFE11D48),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...paginateItems(_purchaseOrders, _poPage).map((po) => _buildPoTableRow(po)),
                    ],
                  ),
                ),
              );
            },
          ),
          if (_purchaseOrders.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: PaginationFooter(
                totalItems: _purchaseOrders.length,
                currentPage: _poPage,
                itemLabel: 'purchase orders',
                onPageChanged: (p) => setState(() => _poPage = p),
              ),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildPoTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1.0),
        ),
      ),
      child: Row(
        children: [
          _buildThFlex('PO DETAILS', flex: 18, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('SUPPLIER & GST', flex: 20, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('ITEMS', flex: 16, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('OUTWARD PAYABLES', flex: 18, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('STATUS', flex: 16, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('ACTIONS', flex: 14, alignment: Alignment.centerRight),
        ],
      ),
    );
  }

  Widget _buildPoTableRow(_PurchaseBillItem po) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  po.poNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 3),
                Text(
                  'Date: ${po.date} | Due: ${po.dueDate}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  po.supplier,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 3),
                Text(
                  'GSTIN: ${po.gstin}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  po.itemName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 3),
                Text(
                  'Qty: ${po.qty} @ ${_formatIndianCurrency(po.rate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatIndianCurrency(po.totalPayable),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 2),
                Text(
                  'CGST: ${_formatIndianCurrency(po.cgst)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                ),
                Text(
                  'SGST: ${_formatIndianCurrency(po.sgst)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 16,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  po.status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 16,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ElevatedButton.icon(
                  onPressed: () => _openReceiveGoodsModal(po),
                  icon: const Icon(LucideIcons.packageCheck, size: 13),
                  label: const Text('Receive Goods', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF15803D),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // TAB 1: PURCHASE BILLS & INVOICES - Image 2
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildPurchaseBillsTab(double screenWidth) {
    final query = _billSearchController.text.trim().toLowerCase();
    final filteredBills = query.isEmpty
        ? _purchaseBills
        : _purchaseBills.where((b) {
            return b.poNumber.toLowerCase().contains(query) ||
                b.supplier.toLowerCase().contains(query) ||
                b.itemName.toLowerCase().contains(query);
          }).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header inside Card (Image 2)
          Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 750;

                final titleBlock = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Purchase Bills',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 3),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        children: [
                          const TextSpan(text: 'Bills with '),
                          TextSpan(
                            text: 'Pending Goods',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.amber.shade800,
                            ),
                          ),
                          const TextSpan(text: ' status need warehouse confirmation before GSTR-2B ITC is activated.'),
                        ],
                      ),
                    ),
                  ],
                );

                final searchBox = SizedBox(
                  width: isNarrow ? double.infinity : 280,
                  height: 40,
                  child: TextField(
                    controller: _billSearchController,
                    onChanged: (v) => setState(() {}),
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      hintText: 'Search suppliers or bill numbe...',
                      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                      prefixIcon: const Icon(LucideIcons.search, size: 15, color: Color(0xFF94A3B8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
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
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
                      ),
                    ),
                  ),
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleBlock,
                      const SizedBox(height: 12),
                      searchBox,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: titleBlock),
                    const SizedBox(width: 16),
                    searchBox,
                  ],
                );
              },
            ),
          ),

          // Data Table wrapped in horizontal scroll view
          if (screenWidth < 768 && !AppColors.isDesktopPlatform(context))
            _buildMobileBillsCardList(paginateItems(filteredBills, _billPage))
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final tableWidth = math.max(constraints.maxWidth, 1020.0);

                return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: tableWidth,
                  child: Column(
                    children: [
                      // Table Header (Image 2)
                      _buildPoTableHeader(),

                      // Rows (Image 2 exact items)
                      ...paginateItems(filteredBills, _billPage).map((bill) => _buildPurchaseBillRow(bill)),
                    ],
                  ),
                ),
              );
            },
          ),
          if (filteredBills.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: PaginationFooter(
                totalItems: filteredBills.length,
                currentPage: _billPage,
                itemLabel: 'purchase bills',
                onPageChanged: (p) => setState(() => _billPage = p),
              ),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildPurchaseBillRow(_PurchaseBillItem bill) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Row(
        children: [
          // PO DETAILS
          Expanded(
            flex: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bill.poNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Date: ${bill.date} | Due: ${bill.dueDate}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // SUPPLIER & GST
          Expanded(
            flex: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bill.supplier,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  bill.gstin == 'Unregistered' ? 'Unregistered' : 'GSTIN: ${bill.gstin}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: bill.gstin == 'Unregistered' ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // ITEMS
          Expanded(
            flex: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bill.itemName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Qty: ${bill.qty} @ ${_formatIndianCurrency(bill.rate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // OUTWARD PAYABLES
          Expanded(
            flex: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatIndianCurrency(bill.totalPayable),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'CGST (9%): ${_formatIndianCurrency(bill.cgst)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                ),
                Text(
                  'SGST (9%): ${_formatIndianCurrency(bill.sgst)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // STATUS PILL (Image 2)
          Expanded(
            flex: 16,
            child: Align(
              alignment: Alignment.centerLeft,
              child: bill.isCompleted
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.checkCircle2, size: 13, color: Color(0xFF16A34A)),
                          SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'Completed',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF16A34A),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.clock, size: 12, color: Colors.blueGrey.shade600),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              bill.status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.blueGrey.shade700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 8),

          // ACTIONS (Image 6)
          Expanded(
            flex: 14,
            child: Align(
              alignment: Alignment.centerRight,
              child: bill.isCompleted
                  ? Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _showBillDetailsModal(bill),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'COMPLETED',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF15803D),
                            ),
                          ),
                        ),
                      ),
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: OutlinedButton.icon(
                        onPressed: () => _openRecordBillPaymentModal(bill),
                        icon: const Icon(LucideIcons.wallet, size: 13, color: Color(0xFF2563EB)),
                        label: const Text(
                          'Pay Balance',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF2563EB)),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFEFF6FF),
                          side: const BorderSide(color: Color(0xFFBFDBFE)),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // TAB 2: PURCHASE RETURNS (SUPPLIERS) - Image 3
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildPurchaseReturnsTab(double screenWidth) {
    final query = _returnSearchController.text.trim().toLowerCase();
    final filteredReturns = query.isEmpty
        ? _purchaseReturns
        : _purchaseReturns.where((r) {
            return r.refId.toLowerCase().contains(query) ||
                r.supplier.toLowerCase().contains(query) ||
                r.itemName.toLowerCase().contains(query);
          }).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header inside Card (Image 3)
          Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 650;

                final titleBlock = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Purchase Returns (Suppliers)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Manage supplier defective product returns, debit notes, and refund statuses.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                );

                final actionBtn = ElevatedButton.icon(
                  onPressed: _showPurchaseReturnDialog,
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: const Text(
                    'New Supplier Return',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669), // Emerald Green
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleBlock,
                      const SizedBox(height: 12),
                      actionBtn,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: titleBlock),
                    const SizedBox(width: 16),
                    actionBtn,
                  ],
                );
              },
            ),
          ),

          // Table Structure (Image 3)
          if (screenWidth < 768 && !AppColors.isDesktopPlatform(context))
            _buildMobileReturnsCardList(paginateItems(filteredReturns, _returnPage))
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final tableWidth = math.max(constraints.maxWidth, 960.0);

                return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: tableWidth,
                  child: Column(
                    children: [
                      // Header Strip (Image 3)
                      Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0)),
                            bottom: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Row(
                          children: [
                            _buildThFlex('REF BILL / PURCHASE ID', flex: 20),
                            const SizedBox(width: 8),
                            _buildThFlex('SUPPLIER', flex: 20),
                            const SizedBox(width: 8),
                            _buildThFlex('ITEMS RETURNED', flex: 26),
                            const SizedBox(width: 8),
                            _buildThFlex('REFUND AMOUNT', flex: 18),
                            const SizedBox(width: 8),
                            _buildThFlex('STATUS', flex: 16, alignment: Alignment.centerRight),
                          ],
                        ),
                      ),

                      // Rows (Image 3)
                      ...paginateItems(filteredReturns, _returnPage).map((ret) => _buildPurchaseReturnRow(ret)),
                    ],
                  ),
                ),
              );
            },
          ),
          if (filteredReturns.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: PaginationFooter(
                totalItems: filteredReturns.length,
                currentPage: _returnPage,
                itemLabel: 'purchase returns',
                onPageChanged: (p) => setState(() => _returnPage = p),
              ),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildPurchaseReturnRow(_PurchaseReturnItem ret) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Row(
        children: [
          // REF BILL / PURCHASE ID
          Expanded(
            flex: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ret.refId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Original Bill Ref',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // SUPPLIER
          Expanded(
            flex: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ret.supplier,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Registered Supplier',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // ITEMS RETURNED (capsule with itemName & returned units)
          Expanded(
            flex: 26,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ret.itemName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Returned: ${ret.returnedQty} Units',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // REFUND AMOUNT
          Expanded(
            flex: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatIndianCurrency(ret.refundAmount),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Credit Note Applied',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // STATUS
          Expanded(
            flex: 16,
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7).withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.checkCircle2, size: 12, color: Color(0xFF16A34A)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        ret.status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF16A34A),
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

  Widget _buildMobilePoCardList(List<_PurchaseBillItem> items) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF1F2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.shoppingBag, size: 32, color: Color(0xFFE11D48)),
              ),
              const SizedBox(height: 14),
              const Text(
                'No active purchase orders found',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Create a new purchase order cycle with vendor terms to get started.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _showNewPODialog,
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text('Create Purchase Order', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE11D48),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final po = items[index];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: PO Number, Status, More Menu
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            po.poNumber,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Color(0xFF0F172A),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              po.status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(LucideIcons.moreVertical, size: 16, color: Color(0xFF64748B)),
                    onPressed: () => _showBillDetailsModal(po),
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Supplier & GSTIN
              Text(
                po.supplier,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
              const SizedBox(height: 2),
              Wrap(
                spacing: 10,
                runSpacing: 2,
                children: [
                  Text('GSTIN: ${po.gstin}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                  Text('Date: ${po.date} | Due: ${po.dueDate}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                ],
              ),
              const SizedBox(height: 8),

              // Item details
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        po.itemName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F172A)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Qty: ${po.qty} @ ${_formatIndianCurrency(po.rate)}',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Total payable & Tax breakdown
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CGST: ${_formatIndianCurrency(po.cgst)} | SGST: ${_formatIndianCurrency(po.sgst)}',
                          style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Total Payable',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatIndianCurrency(po.totalPayable),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMobileBillsCardList(List<_PurchaseBillItem> items) {
    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        child: Column(
          children: const [
            Icon(LucideIcons.fileText, size: 36, color: Color(0xFF94A3B8)),
            SizedBox(height: 8),
            Text(
              'No purchase bills found',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final bill = items[index];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: PO Number and Status Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      bill.poNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Color(0xFF0F172A),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  bill.isCompleted
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.checkCircle2, size: 12, color: Color(0xFF16A34A)),
                              SizedBox(width: 4),
                              Text(
                                'Completed',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                              ),
                            ],
                          ),
                        )
                      : Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.clock, size: 12, color: Colors.blueGrey.shade600),
                              const SizedBox(width: 4),
                              Text(
                                bill.status,
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.blueGrey.shade700),
                              ),
                            ],
                          ),
                        ),
                ],
              ),
              const SizedBox(height: 6),

              // Supplier & GSTIN
              Text(
                bill.supplier,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
              const SizedBox(height: 2),
              Wrap(
                spacing: 10,
                runSpacing: 2,
                children: [
                  Text(
                    bill.gstin == 'Unregistered' ? 'Unregistered' : 'GSTIN: ${bill.gstin}',
                    style: TextStyle(fontSize: 11, color: bill.gstin == 'Unregistered' ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                  ),
                  Text('Date: ${bill.date} | Due: ${bill.dueDate}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                ],
              ),
              const SizedBox(height: 8),

              // Items
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        bill.itemName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F172A)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Qty: ${bill.qty} @ ${_formatIndianCurrency(bill.rate)}',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Payables & Tax
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CGST (9%): ${_formatIndianCurrency(bill.cgst)} | SGST (9%): ${_formatIndianCurrency(bill.sgst)}',
                          style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Total Payable',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatIndianCurrency(bill.totalPayable),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Action button
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  onPressed: () => _showBillDetailsModal(bill),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  child: Text(
                    bill.isCompleted ? 'View Details' : 'Supplier Status',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMobileReturnsCardList(List<_PurchaseReturnItem> items) {
    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        child: Column(
          children: const [
            Icon(LucideIcons.rotateCcw, size: 36, color: Color(0xFF94A3B8)),
            SizedBox(height: 8),
            Text(
              'No purchase returns found',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final ret = items[index];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Ref ID & Status
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      ret.refId,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Color(0xFF0F172A),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7).withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.checkCircle2, size: 12, color: Color(0xFF16A34A)),
                        const SizedBox(width: 4),
                        Text(
                          ret.status,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF16A34A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Supplier
              Text(
                ret.supplier,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
              const SizedBox(height: 8),

              // Item capsule
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        ret.itemName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F172A)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Returned: ${ret.returnedQty} Units',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Refund Amount
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'Credit Note Applied',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatIndianCurrency(ret.refundAmount),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SHARED TABLE HEADER CELL HELPER
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildThFlex(
    String label, {
    required int flex,
    bool withFilter = false,
    Alignment alignment = Alignment.centerLeft,
  }) {
    final isMobile = MediaQuery.of(context).size.width < 900;
    return Expanded(
      flex: flex,
      child: Align(
        alignment: alignment,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: isMobile ? 11 : 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E293B),
                  letterSpacing: 0.3,
                ),
              ),
            ),
            if (withFilter) ...[
              const SizedBox(width: 4),
              const Icon(LucideIcons.chevronsUpDown, size: 12, color: Color(0xFF94A3B8)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTh(
    String label, {
    required double width,
    bool withFilter = false,
    Alignment alignment = Alignment.centerLeft,
  }) {
    return SizedBox(
      width: width,
      child: Align(
        alignment: alignment,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
                letterSpacing: 0.4,
              ),
            ),
            if (withFilter) ...[
              const SizedBox(width: 4),
              const Icon(LucideIcons.chevronsUpDown, size: 12, color: Color(0xFF94A3B8)),
            ],
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DIALOG 1: LOG PURCHASE RETURN (DEBIT NOTE) - Image 4
  // ═══════════════════════════════════════════════════════════════════════════

  void _showPurchaseReturnDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) {
        return _PurchaseReturnDialog(
          onReturnSaved: (newReturn) {
            if (!mounted) return;
            AppSnackbar.show(
              this.context,
              'Purchase return creation (POST /returns) is not available in the current backend API.',
              type: SnackType.info,
            );
          },
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DIALOG 2: NEW PURCHASE ORDER (PO)
  // ═══════════════════════════════════════════════════════════════════════════

  void _openStockRequisitionModal() {
    String selectedBranch = 'Main Showroom';
    String selectedTaxMode = 'GST Tax Registered';
    String selectedWarehouse = 'Chennai godown';
    String paymentMode = 'Credit (Unpaid)';
    final now = DateTime.now();
    final due = now.add(const Duration(days: 30));
    final purchaseDateCtrl = TextEditingController(
      text: '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}',
    );
    final dueDateCtrl = TextEditingController(
      text: '${due.day.toString().padLeft(2, '0')}/${due.month.toString().padLeft(2, '0')}/${due.year}',
    );
    final rows = <_ProductRowData>[_ProductRowData()];

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isSmall = MediaQuery.of(context).size.width < 680;
            double subtotal = 0;
            double totalDiscount = 0;
            double totalGst = 0;
            for (final r in rows) {
              final lineSub = r.subtotal;
              final lineDisc = lineSub * (r.numericDiscount / 100.0);
              final taxable = lineSub - lineDisc;
              final lineGst = taxable * r.gstRate;
              subtotal += lineSub;
              totalDiscount += lineDisc;
              totalGst += lineGst;
            }
            final grandTotal = (subtotal - totalDiscount) + totalGst;

            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              insetPadding: EdgeInsets.symmetric(horizontal: isSmall ? 10 : 24, vertical: 18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isSmall ? 14 : 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'New Branch Stock Requisition (Internal PO)',
                                  style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, color: Color(0xFF4338CA)),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Requisition Reference: BILL-1434 • Requesting stock from Main Showroom',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(LucideIcons.x, size: 17, color: Color(0xFF64748B)),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(LucideIcons.user, size: 14, color: Color(0xFF475569)),
                                SizedBox(width: 6),
                                Text('SUPPLIER METADATA', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
                              ],
                            ),
                            const SizedBox(height: 10),
                            LayoutBuilder(
                              builder: (context, c) {
                                final w = c.maxWidth < 520 ? c.maxWidth : (c.maxWidth - 30) / 4;
                                Widget metaBox(String label, Widget child) => SizedBox(
                                      width: w,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                                          const SizedBox(height: 5),
                                          child,
                                        ],
                                      ),
                                    );
                                return Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    metaBox(
                                      'Supplier Name',
                                      DropdownButtonFormField<String>(
                                        value: selectedBranch,
                                        isExpanded: true,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          filled: true,
                                          fillColor: Colors.white,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                        ),
                                        items: const ['Main Showroom', 'Central Warehouse', 'North Branch']
                                            .map((b) => DropdownMenuItem(value: b, child: Text(b, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))))
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) setModalState(() => selectedBranch = v);
                                        },
                                      ),
                                    ),
                                    metaBox(
                                      'GSTIN Number',
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                        ),
                                        child: const Text('INTERNAL-TRANSFER', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                      ),
                                    ),
                                    metaBox(
                                      'Billing Address',
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                        ),
                                        child: Text('$selectedBranch / Central', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5)),
                                      ),
                                    ),
                                    metaBox(
                                      'Contact Phone',
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                        ),
                                        child: const Text('Internal Stock Deposit', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5)),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, c) {
                          final w = c.maxWidth < 520 ? c.maxWidth : (c.maxWidth - 30) / 4;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: w,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Tax Mode', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                                    const SizedBox(height: 5),
                                    DropdownButtonFormField<String>(
                                      value: selectedTaxMode,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                      ),
                                      items: const ['GST Tax Registered', 'Non-GST Internal Transfer']
                                          .map((t) => DropdownMenuItem(value: t, child: Text(t, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))))
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) setModalState(() => selectedTaxMode = v);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: w,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Purchase Date', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                                    const SizedBox(height: 5),
                                    TextField(
                                      controller: purchaseDateCtrl,
                                      readOnly: true,
                                      style: const TextStyle(fontSize: 12),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        suffixIcon: const Icon(LucideIcons.calendar, size: 14),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: w,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Due Date', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                                    const SizedBox(height: 5),
                                    TextField(
                                      controller: dueDateCtrl,
                                      readOnly: true,
                                      style: const TextStyle(fontSize: 12),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        suffixIcon: const Icon(LucideIcons.calendar, size: 14),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: w,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Target Warehouse', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                                    const SizedBox(height: 5),
                                    DropdownButtonFormField<String>(
                                      value: selectedWarehouse,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                      ),
                                      items: const ['Chennai godown', 'Tiruvallur godown', 'Main Warehouse']
                                          .map((w) => DropdownMenuItem(value: w, child: Text(w, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))))
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) setModalState(() => selectedWarehouse = v);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 10,
                              runSpacing: 8,
                              children: [
                                const Text('ITEMIZED PRODUCTS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF15803D))),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: () {
                                        AppSnackbar.show(context, 'Product catalog quick-create opened.', type: SnackType.info);
                                      },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF15803D),
                                        side: const BorderSide(color: Color(0xFFA7F3D0)),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      child: const Text('+ Create Product', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                    ),
                                    ElevatedButton(
                                      onPressed: () => setModalState(() => rows.add(_ProductRowData())),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF14532D),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      child: const Text('+ Add Row', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ...rows.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final r = entry.value;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 170,
                                      child: Builder(
                                        builder: (context) {
                                          final apiProducts = ref.watch(purchaseStateProvider).products.data;
                                          final productNames = <String>{
                                            '-- Select Product --',
                                            ...apiProducts.map((p) => p.name).where((n) => n.isNotEmpty),
                                          }.toList();
                                          final currentVal = productNames.contains(r.productName)
                                              ? r.productName
                                              : '-- Select Product --';
                                          return DropdownButtonFormField<String>(
                                            value: currentVal,
                                            isExpanded: true,
                                            decoration: InputDecoration(
                                              isDense: true,
                                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                            ),
                                            items: productNames
                                                .map((p) => DropdownMenuItem(value: p, child: Text(p, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))))
                                                .toList(),
                                            onChanged: (v) {
                                              if (v == null) return;
                                              setModalState(() {
                                                r.productName = v;
                                                final matched = apiProducts.where((p) => p.name == v).firstOrNull;
                                                if (matched != null) {
                                                  r.sku = matched.sku;
                                                  if (matched.purchasePrice > 0) {
                                                    r.cost = matched.purchasePrice.toStringAsFixed(0);
                                                  }
                                                }
                                              });
                                            },
                                          );
                                        },
                                      ),
                                    ),
                                    SizedBox(
                                      width: 78,
                                      child: TextField(
                                        controller: r.costController,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setModalState(() {}),
                                        decoration: InputDecoration(
                                          labelText: 'Cost',
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 62,
                                      child: TextField(
                                        controller: r.qtyController,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setModalState(() {}),
                                        decoration: InputDecoration(
                                          labelText: 'Qty',
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 68,
                                      child: TextField(
                                        controller: r.discountController,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setModalState(() {}),
                                        decoration: InputDecoration(
                                          labelText: 'Disc%',
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 78,
                                      child: DropdownButtonFormField<String>(
                                        value: r.gst,
                                        isExpanded: true,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        items: const ['0%', '5%', '12%', '18%', '28%']
                                            .map((g) => DropdownMenuItem(value: g, child: Text(g, style: const TextStyle(fontSize: 12))))
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) setModalState(() => r.gst = v);
                                        },
                                      ),
                                    ),
                                    if (rows.length > 1)
                                      IconButton(
                                        icon: const Icon(LucideIcons.x, size: 15, color: Color(0xFFEF4444)),
                                        onPressed: () => setModalState(() => rows.removeAt(idx)),
                                      ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, c) {
                          final stacked = c.maxWidth < 540;
                          final modeWidget = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('PAYMENT MODE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: ['Credit (Unpaid)', 'Cash', 'UPI', 'Bank'].map((m) {
                                  final active = paymentMode == m;
                                  return ChoiceChip(
                                    label: Text(m, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                    selected: active,
                                    selectedColor: const Color(0xFFDCFCE7),
                                    onSelected: (_) => setModalState(() => paymentMode = m),
                                  );
                                }).toList(),
                              ),
                            ],
                          );
                          final summaryWidget = Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Subtotal:', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                                    Text(_formatIndianCurrency(subtotal), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Total Discount:', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                                    Text('-${_formatIndianCurrency(totalDiscount)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFDC2626))),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Input Tax (GST):', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                                    Text(_formatIndianCurrency(totalGst), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                                const Divider(height: 14),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Grand Total Due:', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                    Text(_formatIndianCurrency(grandTotal), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF15803D))),
                                  ],
                                ),
                              ],
                            ),
                          );
                          if (stacked) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [modeWidget, const SizedBox(height: 12), summaryWidget],
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: modeWidget),
                              const SizedBox(width: 14),
                              Expanded(child: summaryWidget),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            final reqNo = 'REQ-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                            try {
                              await ref.read(purchaseStateProvider.notifier).createPurchase({
                                'supplier_name': selectedBranch,
                                'purchase_number': reqNo,
                                'purchase_date': purchaseDateCtrl.text,
                                'due_date': dueDateCtrl.text,
                                'order_type': 'INTERNAL_REQUISITION',
                                'items': rows
                                    .map((r) => {
                                          'name': r.productName == '-- Select Product --'
                                              ? 'Internal Stock Request'
                                              : r.productName,
                                          'quantity': r.numericQty,
                                          'unit_price': r.numericCost,
                                          'tax_percentage': r.gstRate * 100,
                                        })
                                    .toList(),
                                'grand_total': grandTotal,
                                'paid_amount': 0,
                                'payment_status': 'pending',
                              });
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!mounted) return;
                              AppSnackbar.show(
                                this.context,
                                'Stock Requisition $reqNo created for $selectedWarehouse.',
                                type: SnackType.success,
                              );
                            } catch (e) {
                              if (mounted) {
                                AppSnackbar.show(this.context, 'Request failed: $e', type: SnackType.error);
                              }
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF14532D),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Save & Complete Purchase Document', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showNewPODialog() {
    ref.read(purchaseStateProvider.notifier).ensureFormDependencies();
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) {
        return _NewPODialog(
          onPOSaved: (newPO) async {
            try {
              final created = await ref.read(purchaseStateProvider.notifier).createPurchase({
                'supplier_name': newPO.supplier,
                'supplier_gstin': newPO.gstin,
                'purchase_number': newPO.poNumber,
                'purchase_date': newPO.date,
                'due_date': newPO.dueDate,
                'order_type': 'PO',
                'items': [
                  {
                    'name': newPO.itemName,
                    'quantity': newPO.qty,
                    'unit_price': newPO.rate,
                    'tax_percentage': newPO.totalPayable > 0 && (newPO.cgst + newPO.sgst) > 0
                        ? (((newPO.cgst + newPO.sgst) / (newPO.totalPayable - newPO.cgst - newPO.sgst)) * 100).round()
                        : 18,
                  }
                ],
                'grand_total': newPO.totalPayable,
                'paid_amount': newPO.paidAmount,
                'payment_status': newPO.paidAmount >= newPO.totalPayable && newPO.totalPayable > 0
                    ? 'paid'
                    : 'pending',
              });
              if (!mounted) return;
              setState(() => _activeTab = 0);
              AppSnackbar.show(
                this.context,
                'Purchase Order ${created.purchaseNumber} created successfully!',
                type: SnackType.success,
              );
            } catch (e) {
              if (!mounted) return;
              AppSnackbar.show(this.context, 'Failed to create PO: $e', type: SnackType.error);
            }
          },
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DIALOG 3: REGISTER NEW PURCHASE BILL
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> _showNewPurchaseBillDialog() async {
    try {
      await ref.read(purchaseStateProvider.notifier).checkPurchaseBillQuota();
    } on SubscriptionLimitException catch (error) {
      if (mounted) await showSubscriptionLimit(context, error);
      return;
    } catch (_) {
      if (mounted) {
        await showSubscriptionLimit(context, const SubscriptionLimitException(
          'Could not check purchase bill usage. Try again.',
          showUpgrade: false,
        ));
      }
      return;
    }
    if (!mounted) return;
    ref.read(purchaseStateProvider.notifier).ensureFormDependencies();
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) {
        return _NewPurchaseBillDialog(
          onBillSaved: (newBill) async {
            try {
              final created = await ref.read(purchaseStateProvider.notifier).createPurchase({
                'supplier_name': newBill.supplier,
                'supplier_gstin': newBill.gstin,
                'purchase_number': newBill.poNumber,
                'purchase_date': newBill.date,
                'due_date': newBill.dueDate,
                'order_type': 'BILL',
                'items': [
                  {
                    'name': newBill.itemName,
                    'quantity': newBill.qty,
                    'unit_price': newBill.rate,
                    'tax_percentage': newBill.totalPayable > 0 && (newBill.cgst + newBill.sgst) > 0
                        ? (((newBill.cgst + newBill.sgst) / (newBill.totalPayable - newBill.cgst - newBill.sgst)) * 100).round()
                        : 18,
                  }
                ],
                'grand_total': newBill.totalPayable,
                'paid_amount': newBill.paidAmount,
                'payment_status': newBill.paidAmount >= newBill.totalPayable && newBill.totalPayable > 0
                    ? 'paid'
                    : 'pending',
              });
              if (!mounted) return;
              setState(() => _activeTab = 1);
              AppSnackbar.show(
                this.context,
                'Purchase Bill ${created.purchaseNumber} registered successfully!',
                type: SnackType.success,
              );
            } on SubscriptionLimitException catch (error) {
              if (mounted) await showSubscriptionLimit(this.context, error);
            } catch (e) {
              if (!mounted) return;
              AppSnackbar.show(this.context, 'Failed to register bill: $e', type: SnackType.error);
            }
          },
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DETAIL SHEET
  // ═══════════════════════════════════════════════════════════════════════════

  void _openRecordBillPaymentModal(_PurchaseBillItem bill) {
    final dueAmt = bill.outstandingAmount > 0 ? bill.outstandingAmount : bill.totalPayable;
    final amountCtrl = TextEditingController(text: dueAmt.toStringAsFixed(0));
    String paymentMode = 'Cash';
    String selectedBankAccount = '-- Default Account --';
    bool submitting = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(LucideIcons.wallet, size: 18, color: Color(0xFF2563EB)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Record Payment',
                                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                ),
                                Text(
                                  '${bill.poNumber} • ${bill.supplier}',
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(LucideIcons.x, size: 17, color: Color(0xFF64748B)),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, c) {
                          final cols = c.maxWidth < 340 ? 1 : 3;
                          const sp = 8.0;
                          final w = (c.maxWidth - sp * (cols - 1)) / cols;
                          Widget box(String label, String val, Color bg, Color fg) => SizedBox(
                                width: w,
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: bg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                                      const SizedBox(height: 3),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(val, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: fg)),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                          return Wrap(
                            spacing: sp,
                            runSpacing: sp,
                            children: [
                              box('Bill Amount', _formatIndianCurrency(bill.totalPayable), const Color(0xFFF8FAFC), const Color(0xFF0F172A)),
                              box('Already Paid', _formatIndianCurrency(bill.paidAmount), const Color(0xFFECFDF5), const Color(0xFF15803D)),
                              box('Pending Due', _formatIndianCurrency(bill.outstandingAmount), const Color(0xFFFEF3C7), const Color(0xFFB45309)),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      const Text('Payment Amount (₹)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                      const SizedBox(height: 6),
                      TextField(
                        controller: amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text('Payment Mode', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                      const SizedBox(height: 6),
                      Row(
                        children: ['Cash', 'Bank', 'UPI'].map((mode) {
                          final active = paymentMode == mode;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(right: mode == 'UPI' ? 0 : 8),
                              child: InkWell(
                                onTap: () => setModalState(() => paymentMode = mode),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: active ? const Color(0xFFECFDF5) : Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: active ? const Color(0xFF15803D) : const Color(0xFFE2E8F0),
                                      width: active ? 1.4 : 1,
                                    ),
                                  ),
                                  child: Text(
                                    mode,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: active ? const Color(0xFF15803D) : const Color(0xFF334155),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      if (paymentMode == 'Bank' || paymentMode == 'UPI') ...[
                        const SizedBox(height: 14),
                        const Text('Select Bank Account', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: selectedBankAccount,
                          isExpanded: true,
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          ),
                          items: const [
                            '-- Default Account --',
                            'Main Business Bank',
                            'Petty Cash / UPI',
                          ].map((a) => DropdownMenuItem(value: a, child: Text(a, style: const TextStyle(fontSize: 12.5)))).toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => selectedBankAccount = v);
                          },
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF334155),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                            child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            onPressed: submitting
                                ? null
                                : () async {
                                    final amt = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
                                    if (amt <= 0) {
                                      AppSnackbar.show(context, 'Enter a valid payment amount.', type: SnackType.info);
                                      return;
                                    }
                                    if (bill.outstandingAmount > 0 && amt > bill.outstandingAmount) {
                                      AppSnackbar.show(
                                        context,
                                        'Payment cannot exceed pending due (${_formatIndianCurrency(bill.outstandingAmount)}).',
                                        type: SnackType.error,
                                      );
                                      return;
                                    }
                                    if (bill.id.isEmpty) {
                                      AppSnackbar.show(context, 'Purchase ID is missing.', type: SnackType.error);
                                      return;
                                    }
                                    setModalState(() => submitting = true);
                                    try {
                                      await ref.read(purchaseStateProvider.notifier).recordPayment(
                                        purchaseId: bill.id,
                                        payload: {
                                          'amount': amt,
                                          'payment_mode': paymentMode,
                                          'notes': selectedBankAccount != '-- Default Account --'
                                              ? 'Account: $selectedBankAccount'
                                              : 'Purchase bill payment',
                                        },
                                      );
                                      if (!ctx.mounted) return;
                                      Navigator.pop(ctx);
                                      if (!mounted) return;
                                      AppSnackbar.show(
                                        this.context,
                                        'Recorded ${_formatIndianCurrency(amt)} ($paymentMode) for ${bill.poNumber}.',
                                        type: SnackType.success,
                                      );
                                    } catch (e) {
                                      if (mounted) {
                                        setModalState(() => submitting = false);
                                        AppSnackbar.show(this.context, 'Payment failed: $e', type: SnackType.error);
                                      }
                                    }
                                  },
                            icon: const Icon(LucideIcons.circleCheck, size: 15),
                            label: Text(
                              submitting ? 'Saving...' : 'Confirm Payment',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF15803D),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showBillDetailsModal(_PurchaseBillItem bill) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
            maxWidth: 600,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bill.poNumber, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                      const SizedBox(height: 2),
                      Text('Supplier: ${bill.supplier}', style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x, size: 20),
                  ),
                ],
              ),
              const Divider(height: 24),
              _buildDetailRow('Date', bill.date),
              _buildDetailRow('Due Date', bill.dueDate),
              _buildDetailRow('GSTIN', bill.gstin),
              _buildDetailRow('Item & Qty', '${bill.itemName} (Qty: ${bill.qty} @ ${_formatIndianCurrency(bill.rate)})'),
              _buildDetailRow('CGST (9%)', _formatIndianCurrency(bill.cgst)),
              _buildDetailRow('SGST (9%)', _formatIndianCurrency(bill.sgst)),
              _buildDetailRow('Total Payable', _formatIndianCurrency(bill.totalPayable), isBold: true),
              _buildDetailRow('Status', bill.status),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF166534),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 14 : 12.5,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isBold ? const Color(0xFF166534) : const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// IMAGE 4 DIALOG: LOG PURCHASE RETURN (DEBIT NOTE)
// ═════════════════════════════════════════════════════════════════════════════

class _PurchaseReturnDialog extends StatefulWidget {
  final void Function(_PurchaseReturnItem) onReturnSaved;
  const _PurchaseReturnDialog({required this.onReturnSaved});

  @override
  State<_PurchaseReturnDialog> createState() => _PurchaseReturnDialogState();
}

class _PurchaseReturnDialogState extends State<_PurchaseReturnDialog> {
  String _supplierName = '-- Select Active Supplier --';
  final TextEditingController _gstinController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  String _taxMode = 'GST Tax Registered';
  DateTime _purchaseDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  final TextEditingController _targetWarehouseController = TextEditingController();
  String _warehouseDropdown = '-- Select Warehouse --';
  final TextEditingController _reasonController = TextEditingController();
  String _paymentMode = 'Cash';

  final List<_ProductRowData> _rows = [
    _ProductRowData(
      productName: '-- Select Product --',
      sku: '',
      cost: '0',
      qty: '1',
      discount: '0',
      gst: '18%',
    ),
  ];

  @override
  void dispose() {
    _gstinController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _targetWarehouseController.dispose();
    _reasonController.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 720,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Dialog Header (Image 4)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 18, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Log Purchase Return (Debit Note)',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Doc Reference: CN-${DateTime.now().millisecondsSinceEpoch % 9000 + 4000}',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.x, size: 18, color: Color(0xFF475569)),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, color: Color(0xFFF1F5F9)),

              // Scrollable Dialog Body
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. SUPPLIER METADATA CARD (Image 4)
                      _buildSupplierMetadataCard(),

                      const SizedBox(height: 14),

                      // 2. ITEMIZED PRODUCTS CARD (Image 4)
                      _buildItemizedProductsCard(),

                      const SizedBox(height: 14),

                      // 3. WAREHOUSE & REASON (Image 4)
                      _buildWarehouseAndReasonSection(),

                      const SizedBox(height: 16),

                      // 4. PAYMENT MODE & SUMMARY (Image 5)
                      LayoutBuilder(
                        builder: (context, c) => _buildPaymentModeAndSummary(c.maxWidth),
                      ),

                      const SizedBox(height: 18),

                      // Submit Button (Image 5)
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () {
                            final refNum = 'RET-${DateTime.now().millisecondsSinceEpoch % 9000 + 1000}';
                            final item = (_rows.isNotEmpty && _rows.first.productName != '-- Select Supplier First --')
                                ? _rows.first.productName
                                : 'erferfa';
                            final count = _rows.isNotEmpty ? int.tryParse(_rows.first.qty) ?? 1 : 1;
                            final supplier = _supplierName == '-- Select Active Supplier --'
                                ? 'ashwin'
                                : _supplierName;

                            final newReturn = _PurchaseReturnItem(
                              refId: refNum,
                              supplier: supplier,
                              itemName: item,
                              returnedQty: count,
                              refundAmount: 0.0,
                              status: 'COMPLETED',
                            );

                            widget.onReturnSaved(newReturn);
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF166534), // Forest Green
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text(
                            'Save & Complete Purchase Document',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSupplierMetadataCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          const Row(
            children: [
              Icon(LucideIcons.user, size: 14, color: Color(0xFF334155)),
              SizedBox(width: 8),
              Text(
                'SUPPLIER METADATA',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF334155),
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Row 1: Supplier Name, GSTIN, Billing Address, Contact Phone
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 580;

              final col1 = _buildFormField(
                label: 'Supplier Name',
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Consumer(
                    builder: (context, ref, _) {
                      final apiSuppliers = ref.watch(purchaseStateProvider).suppliers.data;
                      final names = <String>{
                        '-- Select Active Supplier --',
                        ...apiSuppliers.map((s) => s.name).where((n) => n.isNotEmpty),
                      }.toList();
                      final currentVal = names.contains(_supplierName)
                          ? _supplierName
                          : '-- Select Active Supplier --';
                      return DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: currentVal,
                          isExpanded: true,
                          icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
                          items: names
                              .map((n) => DropdownMenuItem(
                                    value: n,
                                    child: Text(n, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() {
                              _supplierName = v;
                              final matched = apiSuppliers.where((s) => s.name == v).firstOrNull;
                              if (matched != null) {
                                _gstinController.text = matched.gstin;
                                _addressController.text = matched.address;
                                _phoneController.text = matched.phone;
                              }
                            });
                          },
                        ),
                      );
                    },
                  ),
                ),
              );

              final col2 = _buildFormField(
                label: 'GSTIN Number',
                child: _buildInput(_gstinController, '27AAAAA1111A1Z1'),
              );

              final col3 = _buildFormField(
                label: 'Billing Address',
                child: _buildInput(_addressController, 'Supplier HQ Address'),
              );

              final col4 = _buildFormField(
                label: 'Contact Phone',
                child: _buildInput(_phoneController, '+91 99881...'),
              );

              if (isNarrow) {
                return Column(
                  children: [
                    Row(children: [Expanded(child: col1), const SizedBox(width: 8), Expanded(child: col2)]),
                    const SizedBox(height: 10),
                    Row(children: [Expanded(child: col3), const SizedBox(width: 8), Expanded(child: col4)]),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(flex: 13, child: col1),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col2),
                  const SizedBox(width: 8),
                  Expanded(flex: 11, child: col3),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col4),
                ],
              );
            },
          ),

          const SizedBox(height: 12),

          // Row 2: Tax Mode, Purchase Date, Due Date, Target Warehouse
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 580;

              final col1 = _buildFormField(
                label: 'Tax Mode',
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _taxMode,
                      isExpanded: true,
                      icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
                      items: const [
                        DropdownMenuItem(value: 'GST Tax Registered', child: Text('GST Tax Registered', style: TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: 'GST Composite', child: Text('GST Composite', style: TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: 'Non-GST', child: Text('Non-GST', style: TextStyle(fontSize: 12))),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _taxMode = v);
                      },
                    ),
                  ),
                ),
              );

              final col2 = _buildFormField(
                label: 'Purchase Date',
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _purchaseDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setState(() => _purchaseDate = picked);
                  },
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(_formatDate(_purchaseDate), style: const TextStyle(fontSize: 12))),
                        const Icon(LucideIcons.calendar, size: 14, color: Color(0xFF64748B)),
                      ],
                    ),
                  ),
                ),
              );

              final col3 = _buildFormField(
                label: 'Due Date',
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dueDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setState(() => _dueDate = picked);
                  },
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(_formatDate(_dueDate), style: const TextStyle(fontSize: 12))),
                        const Icon(LucideIcons.calendar, size: 14, color: Color(0xFF64748B)),
                      ],
                    ),
                  ),
                ),
              );

              final col4 = _buildFormField(
                label: 'Target Warehouse',
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Consumer(
                    builder: (context, ref, _) {
                      final apiWarehouses = ref.watch(purchaseStateProvider).warehouses.data;
                      final whNames = <String>{
                        '-- Select Warehouse --',
                        ...apiWarehouses.map((w) => w.name).where((n) => n.isNotEmpty),
                      }.toList();
                      final selected = _targetWarehouseController.text.trim();
                      final currentWh = whNames.contains(selected)
                          ? selected
                          : '-- Select Warehouse --';
                      return DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: currentWh,
                          isExpanded: true,
                          icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
                          items: whNames
                              .map((w) => DropdownMenuItem(
                                    value: w,
                                    child: Text(w, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                  ))
                              .toList(),
                          onTap: () {
                            ref.read(purchaseStateProvider.notifier).fetchWarehouses();
                          },
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _targetWarehouseController.text =
                                    v == '-- Select Warehouse --' ? '' : v;
                              });
                            }
                          },
                        ),
                      );
                    },
                  ),
                ),
              );

              if (isNarrow) {
                return Column(
                  children: [
                    Row(children: [Expanded(child: col1), const SizedBox(width: 8), Expanded(child: col2)]),
                    const SizedBox(height: 10),
                    Row(children: [Expanded(child: col3), const SizedBox(width: 8), Expanded(child: col4)]),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(flex: 13, child: col1),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col2),
                  const SizedBox(width: 8),
                  Expanded(flex: 11, child: col3),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col4),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildItemizedProductsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with + Add Row button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(LucideIcons.layers, size: 14, color: Color(0xFF166534)),
                  SizedBox(width: 8),
                  Text(
                    'ITEMIZED PRODUCTS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF166534),
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () {
                  setState(() {
                    _rows.add(_ProductRowData());
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF166534),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 12, color: Colors.white),
                      SizedBox(width: 4),
                      Text('Add Row', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Dynamic Rows (Image 4)
          ..._rows.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 600;

                  final pName = _buildFormField(
                    label: 'Product Name',
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Consumer(
                        builder: (context, ref, _) {
                          final apiProducts = ref.watch(purchaseStateProvider).products.data;
                          final productNames = <String>{
                            '-- Select Product --',
                            ...apiProducts.map((p) => p.name).where((n) => n.isNotEmpty),
                          }.toList();
                          final currentVal = productNames.contains(item.productName)
                              ? item.productName
                              : '-- Select Product --';
                          return DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: currentVal,
                              isExpanded: true,
                              icon: const Icon(LucideIcons.chevronDown, size: 12, color: Color(0xFF64748B)),
                              items: productNames
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(
                                        p,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v == null) return;
                                setState(() {
                                  item.productName = v;
                                  final matched = apiProducts.where((p) => p.name == v).firstOrNull;
                                  if (matched != null) {
                                    item.sku = matched.sku;
                                    if (matched.purchasePrice > 0) {
                                      item.cost = matched.purchasePrice.toStringAsFixed(0);
                                    }
                                    if (matched.taxPercentage > 0) {
                                      item.gst = '${matched.taxPercentage.toStringAsFixed(0)}%';
                                    }
                                  }
                                });
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  );

                  final sku = _buildFormField(
                    label: 'SKU',
                    child: _buildStaticBox(item.sku),
                  );

                  final cost = _buildFormField(
                    label: 'Purchase Cost (₹)',
                    child: _buildStaticBox(item.cost),
                  );

                  final qty = _buildFormField(
                    label: 'Qty',
                    child: _buildStaticBox(item.qty),
                  );

                  final disc = _buildFormField(
                    label: 'Discount %',
                    child: _buildStaticBox(item.discount),
                  );

                  final gst = _buildFormField(
                    label: 'GST %',
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: item.gst,
                          isExpanded: true,
                          icon: const Icon(LucideIcons.chevronDown, size: 11, color: Color(0xFF64748B)),
                          items: const [
                            DropdownMenuItem(value: '0%', child: Text('0%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '5%', child: Text('5%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '12%', child: Text('12%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '18%', child: Text('18%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '28%', child: Text('28%', style: TextStyle(fontSize: 11))),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => item.gst = v);
                          },
                        ),
                      ),
                    ),
                  );

                  if (isNarrow) {
                    return Column(
                      children: [
                        Row(children: [Expanded(flex: 3, child: pName), const SizedBox(width: 8), Expanded(flex: 2, child: sku)]),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: cost),
                            const SizedBox(width: 6),
                            Expanded(child: qty),
                            const SizedBox(width: 6),
                            Expanded(child: disc),
                            const SizedBox(width: 6),
                            Expanded(child: gst),
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(flex: 22, child: pName),
                      const SizedBox(width: 6),
                      Expanded(flex: 12, child: sku),
                      const SizedBox(width: 6),
                      Expanded(flex: 14, child: cost),
                      const SizedBox(width: 6),
                      Expanded(flex: 10, child: qty),
                      const SizedBox(width: 6),
                      Expanded(flex: 12, child: disc),
                      const SizedBox(width: 6),
                      Expanded(flex: 12, child: gst),
                      if (_rows.length > 1) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(LucideIcons.trash2, size: 15, color: Colors.red),
                          onPressed: () => setState(() => _rows.removeAt(idx)),
                        ),
                      ],
                    ],
                  );
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildWarehouseAndReasonSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Warehouse * (Image 4)
        _buildFormField(
          label: 'Warehouse *',
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Consumer(
              builder: (context, ref, _) {
                final apiWarehouses = ref.watch(purchaseStateProvider).warehouses.data;
                final whNames = <String>{
                  '-- Select Warehouse --',
                  ...apiWarehouses.map((w) => w.name).where((n) => n.isNotEmpty),
                }.toList();
                final currentWh = whNames.contains(_warehouseDropdown)
                    ? _warehouseDropdown
                    : '-- Select Warehouse --';
                return DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: currentWh,
                    isExpanded: true,
                    icon: const Icon(LucideIcons.chevronDown, size: 14, color: Color(0xFF64748B)),
                    items: whNames
                        .map((w) => DropdownMenuItem(
                              value: w,
                              child: Text(w, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _warehouseDropdown = v);
                    },
                  ),
                );
              },
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Reason for Return (Image 4)
        _buildFormField(
          label: 'Reason for Return',
          child: SizedBox(
            height: 42,
            child: TextField(
              controller: _reasonController,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF166534))),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFormField({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
  }

  Widget _buildPaymentModeAndSummary(double maxWidth) {
    final isNarrow = maxWidth < 550;

    final paymentModeSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PAYMENT MODE',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildPayModeBtn('Credit (Unpaid)'),
            _buildPayModeBtn('Cash'),
            _buildPayModeBtn('UPI'),
            _buildPayModeBtn('Bank'),
          ],
        ),
      ],
    );

    final summarySection = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          _buildSummaryLine('Subtotal:', '₹0'),
          const SizedBox(height: 6),
          _buildSummaryLine('Total Discount:', '- ₹0', isRed: true),
          const SizedBox(height: 6),
          _buildSummaryLine('Input Tax (GST):', '₹0'),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: Color(0xFFE2E8F0)),
          ),
          _buildSummaryLine('Grand Total Due:', '₹0', isBold: true),
        ],
      ),
    );

    if (isNarrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          paymentModeSection,
          const SizedBox(height: 14),
          summarySection,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: paymentModeSection),
        const SizedBox(width: 16),
        Expanded(flex: 5, child: summarySection),
      ],
    );
  }

  Widget _buildPayModeBtn(String mode) {
    final isSelected = _paymentMode == mode;
    return InkWell(
      onTap: () => setState(() => _paymentMode = mode),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8.5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF166534) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF166534) : const Color(0xFFE2E8F0),
            width: 1.2,
          ),
        ),
        child: Text(
          mode,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryLine(String label, String value, {bool isRed = false, bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 13 : 11.5,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: isBold ? const Color(0xFF0F172A) : const Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 14.5 : 12,
            fontWeight: FontWeight.bold,
            color: isRed
                ? const Color(0xFFEF4444)
                : (isBold ? const Color(0xFF0F172A) : const Color(0xFF1E293B)),
          ),
        ),
      ],
    );
  }

  Widget _buildInput(TextEditingController controller, String hint) {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller,
        style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
        ),
      ),
    );
  }

  Widget _buildStaticBox(String text) {
    return Container(
      height: 38,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Text(text, style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A), fontWeight: FontWeight.w500)),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// DIALOG 2: NEW PURCHASE ORDER (PO) - Images 3 & 4
// ═════════════════════════════════════════════════════════════════════════════

class _NewPODialog extends StatefulWidget {
  final void Function(_PurchaseBillItem) onPOSaved;
  const _NewPODialog({required this.onPOSaved});

  @override
  State<_NewPODialog> createState() => _NewPODialogState();
}

class _NewPODialogState extends State<_NewPODialog> {
  String _supplierName = '-- Select Active Supplier --';
  final TextEditingController _gstinController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  String _taxMode = 'GST Tax Registered';
  DateTime _purchaseDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  String _targetWarehouse = '-- Select Warehouse --';
  String _paymentMode = 'Credit (Unpaid)';
  final TextEditingController _advancePaymentController = TextEditingController(text: '0');

  final List<String> _availableProducts = [
    '-- Select Product --',
  ];

  late final List<_ProductRowData> _rows;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final notifier = ProviderScope.containerOf(context).read(purchaseStateProvider.notifier);
        notifier.fetchWarehouses();
        notifier.fetchSuppliers();
        notifier.fetchProducts();
      }
    });
    _rows = [
      _ProductRowData(
        productName: '-- Select Product --',
        sku: '',
        cost: '0',
        qty: '1',
        discount: '0',
        gst: '18%',
      ),
    ];
  }

  @override
  void dispose() {
    _gstinController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _advancePaymentController.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  double get _subtotal => _rows.fold(0.0, (sum, r) => sum + r.subtotal);
  double get _totalDiscount => _rows.fold(0.0, (sum, r) => sum + r.discountAmount);
  double get _inputTaxGst => _rows.fold(0.0, (sum, r) => sum + r.gstAmount);
  double get _grandTotal => _rows.fold(0.0, (sum, r) => sum + r.total);

  void _showCreateProductModal() {
    final nameCtrl = TextEditingController();
    final skuCtrl = TextEditingController();
    final costCtrl = TextEditingController(text: '0');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Create New Product', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Product Name', hintText: 'e.g. Apple iPad Pro'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: skuCtrl,
              decoration: const InputDecoration(labelText: 'SKU', hintText: 'e.g. IPAD-PRO'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: costCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Purchase Cost (₹)', hintText: '0'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final newName = nameCtrl.text.trim();
              if (newName.isNotEmpty) {
                final newSku = skuCtrl.text.trim().isEmpty ? 'SKU-01' : skuCtrl.text.trim();
                final newCost = costCtrl.text.trim();
                setState(() {
                  if (!_availableProducts.contains(newName)) {
                    _availableProducts.add(newName);
                  }
                  if (_rows.isNotEmpty) {
                    _rows.first.productName = newName;
                    _rows.first.sku = newSku;
                    _rows.first.cost = newCost;
                  }
                });
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
            ),
            child: const Text('Add Product'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 820,
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header (Image 3)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 18, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'New Purchase Order (PO)',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                              letterSpacing: -0.3,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Doc Reference: PO-3181',
                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.x, size: 18, color: Color(0xFF475569)),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, color: Color(0xFFF1F5F9)),

              // Scrollable Body
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. SUPPLIER METADATA CARD (Image 3)
                      _buildSupplierMetadataCard(),

                      const SizedBox(height: 14),

                      // 2. ITEMIZED PRODUCTS CARD (Image 3)
                      _buildItemizedProductsCard(),

                      const SizedBox(height: 16),

                      // 3. PAYMENT MODE & SUMMARY (Image 4)
                      LayoutBuilder(
                        builder: (context, c) => _buildPaymentModeAndSummary(c.maxWidth),
                      ),

                      const SizedBox(height: 18),

                      // Bottom Button: Save & Complete Purchase Document (Image 4)
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () {
                            final itemDesc = (_rows.isNotEmpty && _rows.first.productName != '-- Select Product --')
                                ? _rows.first.productName
                                : '';
                            final totalQty = _rows.fold<int>(0, (sum, r) => sum + r.numericQty);
                            final avgRate = _rows.isNotEmpty ? _rows.first.numericCost : 0.0;
                            final supplier = _supplierName == '-- Select Active Supplier --'
                                ? ''
                                : _supplierName;
                            if (supplier.isEmpty) {
                              AppSnackbar.show(context, 'Please select an active supplier.', type: SnackType.warning);
                              return;
                            }

                            final po = _PurchaseBillItem(
                              poNumber: 'PO-${DateTime.now().millisecondsSinceEpoch % 10000}',
                              date: '${_purchaseDate.year}-${_purchaseDate.month.toString().padLeft(2, '0')}-${_purchaseDate.day.toString().padLeft(2, '0')}',
                              dueDate: '${_dueDate.year}-${_dueDate.month.toString().padLeft(2, '0')}-${_dueDate.day.toString().padLeft(2, '0')}',
                              supplier: supplier,
                              gstin: _gstinController.text.trim().isEmpty ? 'Unregistered' : _gstinController.text.trim(),
                              itemName: itemDesc.isEmpty ? 'Itemized Order' : itemDesc,
                              qty: totalQty == 0 ? 1 : totalQty,
                              rate: avgRate,
                              totalPayable: _grandTotal,
                              paidAmount: double.tryParse(_advancePaymentController.text.trim()) ?? 0.0,
                              cgst: _inputTaxGst / 2,
                              sgst: _inputTaxGst / 2,
                              warehouseName: _targetWarehouse == '-- Select Warehouse --' ? '' : _targetWarehouse,
                              paymentMode: _paymentMode,
                              status: 'Active',
                            );

                            widget.onPOSaved(po);
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF166534), // Forest Green
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text(
                            'Save & Complete Purchase Document',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSupplierMetadataCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          const Row(
            children: [
              Icon(LucideIcons.user, size: 14, color: Color(0xFF334155)),
              SizedBox(width: 8),
              Text(
                'SUPPLIER METADATA',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF334155),
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Row 1: Supplier Name, GSTIN, Billing Address, Contact Phone
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 620;

              final col1 = _buildFormField(
                label: 'Supplier Name',
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Consumer(
                    builder: (context, ref, _) {
                      final apiSuppliers = ref.watch(purchaseStateProvider).suppliers.data;
                      final names = <String>{
                        '-- Select Active Supplier --',
                        ...apiSuppliers.map((s) => s.name).where((n) => n.isNotEmpty),
                      }.toList();
                      final currentVal = names.contains(_supplierName)
                          ? _supplierName
                          : '-- Select Active Supplier --';
                      return DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: currentVal,
                          isExpanded: true,
                          icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
                          items: names
                              .map((n) => DropdownMenuItem(
                                    value: n,
                                    child: Text(n, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() {
                              _supplierName = v;
                              final matched = apiSuppliers.where((s) => s.name == v).firstOrNull;
                              if (matched != null) {
                                _gstinController.text = matched.gstin;
                                _addressController.text = matched.address;
                                _phoneController.text = matched.phone;
                              }
                            });
                          },
                        ),
                      );
                    },
                  ),
                ),
              );

              final col2 = _buildFormField(
                label: 'GSTIN Number',
                child: _buildInput(_gstinController, '27AAAAA1111A1Z1'),
              );

              final col3 = _buildFormField(
                label: 'Billing Address',
                child: _buildInput(_addressController, 'Supplier HQ Address'),
              );

              final col4 = _buildFormField(
                label: 'Contact Phone',
                child: _buildInput(_phoneController, '+91 99881...'),
              );

              if (constraints.maxWidth < 420) {
                return Column(
                  children: [
                    col1,
                    const SizedBox(height: 10),
                    col2,
                    const SizedBox(height: 10),
                    col3,
                    const SizedBox(height: 10),
                    col4,
                  ],
                );
              }

              if (isNarrow) {
                return Column(
                  children: [
                    Row(children: [Expanded(child: col1), const SizedBox(width: 8), Expanded(child: col2)]),
                    const SizedBox(height: 10),
                    Row(children: [Expanded(child: col3), const SizedBox(width: 8), Expanded(child: col4)]),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(flex: 13, child: col1),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col2),
                  const SizedBox(width: 8),
                  Expanded(flex: 11, child: col3),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col4),
                ],
              );
            },
          ),

          const SizedBox(height: 12),

          // Row 2: Tax Mode, Purchase Date, Due Date (Image 3)
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 620;

              final col1 = _buildFormField(
                label: 'Tax Mode',
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _taxMode,
                      isExpanded: true,
                      icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
                      items: const [
                        DropdownMenuItem(value: 'GST Tax Registered', child: Text('GST Tax Registered', style: TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: 'Unregistered / Composition', child: Text('Unregistered / Composition', style: TextStyle(fontSize: 12))),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _taxMode = v);
                      },
                    ),
                  ),
                ),
              );

              final col2 = _buildFormField(
                label: 'Purchase Date',
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _purchaseDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setState(() => _purchaseDate = picked);
                  },
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(_formatDate(_purchaseDate), style: const TextStyle(fontSize: 12))),
                        const Icon(LucideIcons.calendar, size: 14, color: Color(0xFF64748B)),
                      ],
                    ),
                  ),
                ),
              );

              final col3 = _buildFormField(
                label: 'Due Date',
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dueDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setState(() => _dueDate = picked);
                  },
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(_formatDate(_dueDate), style: const TextStyle(fontSize: 12))),
                        const Icon(LucideIcons.calendar, size: 14, color: Color(0xFF64748B)),
                      ],
                    ),
                  ),
                ),
              );

              final col4 = _buildFormField(
                label: 'Target Warehouse',
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Consumer(
                    builder: (context, ref, _) {
                      final apiWarehouses = ref.watch(purchaseStateProvider).warehouses.data;
                      final whNames = <String>{
                        '-- Select Warehouse --',
                        ...apiWarehouses.map((w) => w.name).where((n) => n.isNotEmpty),
                      }.toList();
                      final currentWh = whNames.contains(_targetWarehouse)
                          ? _targetWarehouse
                          : '-- Select Warehouse --';
                      return DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: currentWh,
                          isExpanded: true,
                          icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
                          items: whNames
                              .map((w) => DropdownMenuItem(
                                    value: w,
                                    child: Text(w, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                  ))
                              .toList(),
                          onTap: () {
                            ref.read(purchaseStateProvider.notifier).fetchWarehouses();
                          },
                          onChanged: (v) {
                            if (v != null) setState(() => _targetWarehouse = v);
                          },
                        ),
                      );
                    },
                  ),
                ),
              );

              if (isNarrow) {
                if (constraints.maxWidth < 420) {
                  return Column(
                    children: [
                      col1,
                      const SizedBox(height: 10),
                      col2,
                      const SizedBox(height: 10),
                      col3,
                      const SizedBox(height: 10),
                      col4,
                    ],
                  );
                }
                return Column(
                  children: [
                    Row(children: [Expanded(child: col1), const SizedBox(width: 8), Expanded(child: col2)]),
                    const SizedBox(height: 10),
                    Row(children: [Expanded(child: col3), const SizedBox(width: 8), Expanded(child: col4)]),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(flex: 13, child: col1),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col2),
                  const SizedBox(width: 8),
                  Expanded(flex: 11, child: col3),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col4),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildItemizedProductsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with + Create Product & + Add Row buttons (Image 3)
          LayoutBuilder(
            builder: (context, constraints) {
              final isVeryNarrow = constraints.maxWidth < 460;
              final titleWidget = const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.layers, size: 14, color: Color(0xFF166534)),
                  SizedBox(width: 8),
                  Text(
                    'ITEMIZED PRODUCTS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF166534),
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              );

              final createBtn = InkWell(
                onTap: _showCreateProductModal,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 12, color: Color(0xFF166534)),
                      SizedBox(width: 4),
                      Text('Create Product', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF166534))),
                    ],
                  ),
                ),
              );

              final addRowBtn = InkWell(
                onTap: () {
                  setState(() {
                    _rows.add(_ProductRowData());
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF166534),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 12, color: Colors.white),
                      SizedBox(width: 4),
                      Text('Add Row', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                ),
              );

              if (isVeryNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleWidget,
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [createBtn, addRowBtn],
                    ),
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  titleWidget,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      createBtn,
                      const SizedBox(width: 8),
                      addRowBtn,
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // Dynamic Rows (Image 3)
          ..._rows.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 620;

                  final pName = _buildFormField(
                    label: 'Product Name',
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Consumer(
                        builder: (context, ref, _) {
                          final apiProducts = ref.watch(purchaseStateProvider).products.data;
                          final productNames = <String>{
                            ..._availableProducts,
                            ...apiProducts.map((p) => p.name).where((n) => n.isNotEmpty),
                          }.toList();
                          final currentVal = productNames.contains(item.productName)
                              ? item.productName
                              : productNames.first;
                          return DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: currentVal,
                              isExpanded: true,
                              icon: const Icon(LucideIcons.chevronDown, size: 12, color: Color(0xFF64748B)),
                              items: productNames.map((p) {
                                return DropdownMenuItem(
                                  value: p,
                                  child: Text(p, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                                );
                              }).toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() {
                                    item.productName = v;
                                    final matched = apiProducts.where((p) => p.name == v).firstOrNull;
                                    if (matched != null) {
                                      item.sku = matched.sku;
                                      if (matched.purchasePrice > 0) {
                                        item.cost = matched.purchasePrice.toStringAsFixed(0);
                                      }
                                      if (matched.taxPercentage > 0) {
                                        item.gst = '${matched.taxPercentage.toStringAsFixed(0)}%';
                                      }
                                    }
                                  });
                                }
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  );

                  final sku = _buildFormField(
                    label: 'SKU',
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: TextEditingController(text: item.sku),
                        onChanged: (val) => item.sku = val,
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
                        ),
                      ),
                    ),
                  );

                  final cost = _buildFormField(
                    label: 'Purchase Cost (₹)',
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: item.costController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
                        ),
                      ),
                    ),
                  );

                  final qty = _buildFormField(
                    label: 'Qty',
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: item.qtyController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
                        ),
                      ),
                    ),
                  );

                  final disc = _buildFormField(
                    label: 'Discount %',
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: item.discountController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
                        ),
                      ),
                    ),
                  );

                  final gst = _buildFormField(
                    label: 'GST %',
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: item.gst,
                          isExpanded: true,
                          icon: const Icon(LucideIcons.chevronDown, size: 11, color: Color(0xFF64748B)),
                          items: const [
                            DropdownMenuItem(value: '0%', child: Text('0%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '5%', child: Text('5%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '12%', child: Text('12%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '18%', child: Text('18%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '28%', child: Text('28%', style: TextStyle(fontSize: 11))),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => item.gst = v);
                            }
                          },
                        ),
                      ),
                    ),
                  );

                  if (isNarrow) {
                    final deleteBtn = _rows.length > 1
                        ? IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(LucideIcons.trash2, size: 15, color: Colors.red),
                            onPressed: () {
                              setState(() {
                                final removed = _rows.removeAt(idx);
                                removed.dispose();
                              });
                            },
                          )
                        : null;

                    if (constraints.maxWidth < 420) {
                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(flex: 3, child: pName),
                              const SizedBox(width: 8),
                              Expanded(flex: 2, child: sku),
                              if (deleteBtn != null) ...[
                                const SizedBox(width: 6),
                                deleteBtn,
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: cost),
                              const SizedBox(width: 8),
                              Expanded(child: qty),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: disc),
                              const SizedBox(width: 8),
                              Expanded(child: gst),
                            ],
                          ),
                        ],
                      );
                    }

                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(flex: 3, child: pName),
                            const SizedBox(width: 8),
                            Expanded(flex: 2, child: sku),
                            if (deleteBtn != null) ...[
                              const SizedBox(width: 6),
                              deleteBtn,
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: cost),
                            const SizedBox(width: 6),
                            Expanded(child: qty),
                            const SizedBox(width: 6),
                            Expanded(child: disc),
                            const SizedBox(width: 6),
                            Expanded(child: gst),
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(flex: 22, child: pName),
                      const SizedBox(width: 6),
                      Expanded(flex: 12, child: sku),
                      const SizedBox(width: 6),
                      Expanded(flex: 14, child: cost),
                      const SizedBox(width: 6),
                      Expanded(flex: 10, child: qty),
                      const SizedBox(width: 6),
                      Expanded(flex: 12, child: disc),
                      const SizedBox(width: 6),
                      Expanded(flex: 12, child: gst),
                      if (_rows.length > 1) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(LucideIcons.trash2, size: 15, color: Colors.red),
                          onPressed: () {
                            setState(() {
                              final removed = _rows.removeAt(idx);
                              removed.dispose();
                            });
                          },
                        ),
                      ],
                    ],
                  );
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPaymentModeAndSummary(double maxWidth) {
    final isNarrow = maxWidth < 550;

    final paymentModeSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PAYMENT MODE',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildPayModeBtn('Credit (Unpaid)'),
            _buildPayModeBtn('Cash'),
            _buildPayModeBtn('UPI'),
            _buildPayModeBtn('Bank'),
          ],
        ),
        const SizedBox(height: 14),
        _buildFormField(
          label: 'Advance Payment Amount (₹)',
          child: SizedBox(
            height: 40,
            child: TextField(
              controller: _advancePaymentController,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Entering an advance payment logs instant cash outflows dynamically.',
          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
        ),
      ],
    );

    final summarySection = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          _buildSummaryLine('Subtotal:', _formatIndianCurrencyAmount(_subtotal)),
          const SizedBox(height: 6),
          _buildSummaryLine('Total Discount:', '- ${_formatIndianCurrencyAmount(_totalDiscount)}', isRed: true),
          const SizedBox(height: 6),
          _buildSummaryLine('Input Tax (GST):', _formatIndianCurrencyAmount(_inputTaxGst)),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: Color(0xFFE2E8F0)),
          ),
          _buildSummaryLine('Grand Total Due:', _formatIndianCurrencyAmount(_grandTotal), isBold: true),
        ],
      ),
    );

    if (isNarrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          paymentModeSection,
          const SizedBox(height: 14),
          summarySection,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: paymentModeSection),
        const SizedBox(width: 16),
        Expanded(flex: 5, child: summarySection),
      ],
    );
  }

  Widget _buildPayModeBtn(String mode) {
    final isSelected = _paymentMode == mode;
    return InkWell(
      onTap: () => setState(() => _paymentMode = mode),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8.5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF166534) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF166534) : const Color(0xFFE2E8F0),
            width: 1.2,
          ),
        ),
        child: Text(
          mode,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryLine(String label, String value, {bool isRed = false, bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 13 : 11.5,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: isBold ? const Color(0xFF0F172A) : const Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 14.5 : 12,
            fontWeight: FontWeight.bold,
            color: isRed
                ? const Color(0xFFEF4444)
                : (isBold ? const Color(0xFF0F172A) : const Color(0xFF1E293B)),
          ),
        ),
      ],
    );
  }

  Widget _buildFormField({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
  }

  Widget _buildInput(TextEditingController controller, String hint) {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller,
        style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// DIALOG 3: REGISTER NEW PURCHASE BILL - Image 5
// ═════════════════════════════════════════════════════════════════════════════

class _NewPurchaseBillDialog extends StatefulWidget {
  final void Function(_PurchaseBillItem) onBillSaved;
  const _NewPurchaseBillDialog({required this.onBillSaved});

  @override
  State<_NewPurchaseBillDialog> createState() => _NewPurchaseBillDialogState();
}

class _NewPurchaseBillDialogState extends State<_NewPurchaseBillDialog> {
  String _supplierName = '-- Select Active Supplier --';
  final TextEditingController _gstinController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  String _taxMode = 'GST Tax Registered';
  DateTime _purchaseDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  final TextEditingController _targetWarehouseController = TextEditingController();
  String _paymentMode = 'Cash';
  final TextEditingController _paidAmountController = TextEditingController(text: '0');

  final List<String> _availableProducts = [
    '-- Select Product --',
  ];

  late final List<_ProductRowData> _rows;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final notifier = ProviderScope.containerOf(context).read(purchaseStateProvider.notifier);
        notifier.fetchWarehouses();
        notifier.fetchSuppliers();
        notifier.fetchProducts();
      }
    });
    _rows = [
      _ProductRowData(
        productName: '-- Select Product --',
        sku: '',
        cost: '0',
        qty: '1',
        discount: '0',
        gst: '18%',
      ),
    ];
  }

  @override
  void dispose() {
    _gstinController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _targetWarehouseController.dispose();
    _paidAmountController.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  double get _subtotal => _rows.fold(0.0, (sum, r) => sum + r.subtotal);
  double get _totalDiscount => _rows.fold(0.0, (sum, r) => sum + r.discountAmount);
  double get _inputTaxGst => _rows.fold(0.0, (sum, r) => sum + r.gstAmount);
  double get _grandTotal => _rows.fold(0.0, (sum, r) => sum + r.total);

  void _showCreateProductModal() {
    final nameCtrl = TextEditingController();
    final skuCtrl = TextEditingController();
    final costCtrl = TextEditingController(text: '0');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Create New Product', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Product Name', hintText: 'e.g. Apple iPad Pro'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: skuCtrl,
              decoration: const InputDecoration(labelText: 'SKU', hintText: 'e.g. IPAD-PRO'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: costCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Purchase Cost (₹)', hintText: '0'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final newName = nameCtrl.text.trim();
              if (newName.isNotEmpty) {
                final newSku = skuCtrl.text.trim().isEmpty ? 'SKU-01' : skuCtrl.text.trim();
                final newCost = costCtrl.text.trim();
                setState(() {
                  if (!_availableProducts.contains(newName)) {
                    _availableProducts.add(newName);
                  }
                  if (_rows.isNotEmpty) {
                    _rows.first.productName = newName;
                    _rows.first.sku = newSku;
                    _rows.first.cost = newCost;
                  }
                });
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
            ),
            child: const Text('Add Product'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 820,
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header (Image 5)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 18, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Register New Purchase Bill',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                              letterSpacing: -0.3,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Doc Reference: BILL-7429',
                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.x, size: 18, color: Color(0xFF475569)),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, color: Color(0xFFF1F5F9)),

              // Scrollable Body
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. SUPPLIER METADATA CARD (Image 5)
                      _buildSupplierMetadataCard(),

                      const SizedBox(height: 14),

                      // 2. ITEMIZED PRODUCTS CARD (Image 5)
                      _buildItemizedProductsCard(),

                      const SizedBox(height: 16),

                      // 3. PAYMENT MODE & SUMMARY
                      LayoutBuilder(
                        builder: (context, c) => _buildPaymentModeAndSummary(c.maxWidth),
                      ),

                      const SizedBox(height: 18),

                      // Bottom Button: Save & Complete Purchase Document
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () {
                            final itemDesc = (_rows.isNotEmpty && _rows.first.productName != '-- Select Product --')
                                ? _rows.first.productName
                                : 'IPH-15';
                            final totalQty = _rows.fold<int>(0, (sum, r) => sum + r.numericQty);
                            final avgRate = _rows.isNotEmpty ? _rows.first.numericCost : 0.0;
                            final supplier = _supplierName == '-- Select Active Supplier --'
                                ? 'jeni fancy 5050'
                                : _supplierName;

                            final bill = _PurchaseBillItem(
                              poNumber: 'BILL-7429',
                              date: '${_purchaseDate.year}-${_purchaseDate.month.toString().padLeft(2, '0')}-${_purchaseDate.day.toString().padLeft(2, '0')}',
                              dueDate: '${_dueDate.year}-${_dueDate.month.toString().padLeft(2, '0')}-${_dueDate.day.toString().padLeft(2, '0')}',
                              supplier: supplier,
                              gstin: _gstinController.text.trim().isEmpty ? '27AAAAA1111A1Z1' : _gstinController.text.trim(),
                              itemName: itemDesc,
                              qty: totalQty == 0 ? 1 : totalQty,
                              rate: avgRate,
                              totalPayable: _grandTotal,
                              cgst: _inputTaxGst / 2,
                              sgst: _inputTaxGst / 2,
                              status: 'Completed',
                              isCompleted: true,
                            );

                            widget.onBillSaved(bill);
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF166534), // Forest Green
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text(
                            'Save & Complete Purchase Document',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSupplierMetadataCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          const Row(
            children: [
              Icon(LucideIcons.user, size: 14, color: Color(0xFF334155)),
              SizedBox(width: 8),
              Text(
                'SUPPLIER METADATA',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF334155),
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Row 1: Supplier Name, GSTIN, Billing Address, Contact Phone
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 620;

              final col1 = _buildFormField(
                label: 'Supplier Name',
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Consumer(
                    builder: (context, ref, _) {
                      final apiSuppliers = ref.watch(purchaseStateProvider).suppliers.data;
                      final names = <String>{
                        '-- Select Active Supplier --',
                        ...apiSuppliers.map((s) => s.name).where((n) => n.isNotEmpty),
                      }.toList();
                      final currentVal = names.contains(_supplierName)
                          ? _supplierName
                          : '-- Select Active Supplier --';
                      return DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: currentVal,
                          isExpanded: true,
                          icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
                          items: names
                              .map((n) => DropdownMenuItem(
                                    value: n,
                                    child: Text(n, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() {
                              _supplierName = v;
                              final matched = apiSuppliers.where((s) => s.name == v).firstOrNull;
                              if (matched != null) {
                                _gstinController.text = matched.gstin;
                                _addressController.text = matched.address;
                                _phoneController.text = matched.phone;
                              }
                            });
                          },
                        ),
                      );
                    },
                  ),
                ),
              );

              final col2 = _buildFormField(
                label: 'GSTIN Number',
                child: _buildInput(_gstinController, '27AAAAA1111A1Z1'),
              );

              final col3 = _buildFormField(
                label: 'Billing Address',
                child: _buildInput(_addressController, 'Supplier HQ Address'),
              );

              final col4 = _buildFormField(
                label: 'Contact Phone',
                child: _buildInput(_phoneController, '+91 99881...'),
              );

              if (isNarrow) {
                return Column(
                  children: [
                    Row(children: [Expanded(child: col1), const SizedBox(width: 8), Expanded(child: col2)]),
                    const SizedBox(height: 10),
                    Row(children: [Expanded(child: col3), const SizedBox(width: 8), Expanded(child: col4)]),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(flex: 13, child: col1),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col2),
                  const SizedBox(width: 8),
                  Expanded(flex: 11, child: col3),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col4),
                ],
              );
            },
          ),

          const SizedBox(height: 12),

          // Row 2: Tax Mode, Purchase Date, Due Date, Target Warehouse (Image 5)
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 620;

              final col1 = _buildFormField(
                label: 'Tax Mode',
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _taxMode,
                      isExpanded: true,
                      icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
                      items: const [
                        DropdownMenuItem(value: 'GST Tax Registered', child: Text('GST Tax Registered', style: TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: 'Unregistered / Composition', child: Text('Unregistered / Composition', style: TextStyle(fontSize: 12))),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _taxMode = v);
                      },
                    ),
                  ),
                ),
              );

              final col2 = _buildFormField(
                label: 'Purchase Date',
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _purchaseDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setState(() => _purchaseDate = picked);
                  },
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(_formatDate(_purchaseDate), style: const TextStyle(fontSize: 12))),
                        const Icon(LucideIcons.calendar, size: 14, color: Color(0xFF64748B)),
                      ],
                    ),
                  ),
                ),
              );

              final col3 = _buildFormField(
                label: 'Due Date',
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dueDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setState(() => _dueDate = picked);
                  },
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(_formatDate(_dueDate), style: const TextStyle(fontSize: 12))),
                        const Icon(LucideIcons.calendar, size: 14, color: Color(0xFF64748B)),
                      ],
                    ),
                  ),
                ),
              );

              final col4 = _buildFormField(
                label: 'Target Warehouse',
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Consumer(
                    builder: (context, ref, _) {
                      final apiWarehouses = ref.watch(purchaseStateProvider).warehouses.data;
                      final whNames = <String>{
                        '-- Select Warehouse --',
                        ...apiWarehouses.map((w) => w.name).where((n) => n.isNotEmpty),
                      }.toList();
                      final selected = _targetWarehouseController.text.trim();
                      final currentWh = whNames.contains(selected)
                          ? selected
                          : '-- Select Warehouse --';
                      return DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: currentWh,
                          isExpanded: true,
                          icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
                          items: whNames
                              .map((w) => DropdownMenuItem(
                                    value: w,
                                    child: Text(w, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                  ))
                              .toList(),
                          onTap: () {
                            ref.read(purchaseStateProvider.notifier).fetchWarehouses();
                          },
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _targetWarehouseController.text =
                                    v == '-- Select Warehouse --' ? '' : v;
                              });
                            }
                          },
                        ),
                      );
                    },
                  ),
                ),
              );

              if (isNarrow) {
                return Column(
                  children: [
                    Row(children: [Expanded(child: col1), const SizedBox(width: 8), Expanded(child: col2)]),
                    const SizedBox(height: 10),
                    Row(children: [Expanded(child: col3), const SizedBox(width: 8), Expanded(child: col4)]),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(flex: 13, child: col1),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col2),
                  const SizedBox(width: 8),
                  Expanded(flex: 11, child: col3),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: col4),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildItemizedProductsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with + Create Product & + Add Row buttons (Image 5)
          LayoutBuilder(
            builder: (context, constraints) {
              final isVeryNarrow = constraints.maxWidth < 460;
              final titleWidget = const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.layers, size: 14, color: Color(0xFF166534)),
                  SizedBox(width: 8),
                  Text(
                    'ITEMIZED PRODUCTS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF166534),
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              );

              final createBtn = InkWell(
                onTap: _showCreateProductModal,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 12, color: Color(0xFF166534)),
                      SizedBox(width: 4),
                      Text('Create Product', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF166534))),
                    ],
                  ),
                ),
              );

              final addRowBtn = InkWell(
                onTap: () {
                  setState(() {
                    _rows.add(_ProductRowData());
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF166534),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 12, color: Colors.white),
                      SizedBox(width: 4),
                      Text('Add Row', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                ),
              );

              if (isVeryNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleWidget,
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [createBtn, addRowBtn],
                    ),
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  titleWidget,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      createBtn,
                      const SizedBox(width: 8),
                      addRowBtn,
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // Dynamic Rows (Image 5)
          ..._rows.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 620;

                  final pName = _buildFormField(
                    label: 'Product Name',
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Consumer(
                        builder: (context, ref, _) {
                          final apiProducts = ref.watch(purchaseStateProvider).products.data;
                          final productNames = <String>{
                            ..._availableProducts,
                            ...apiProducts.map((p) => p.name).where((n) => n.isNotEmpty),
                          }.toList();
                          final currentVal = productNames.contains(item.productName)
                              ? item.productName
                              : productNames.first;
                          return DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: currentVal,
                              isExpanded: true,
                              icon: const Icon(LucideIcons.chevronDown, size: 12, color: Color(0xFF64748B)),
                              items: productNames.map((p) {
                                return DropdownMenuItem(
                                  value: p,
                                  child: Text(p, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                                );
                              }).toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() {
                                    item.productName = v;
                                    final matched = apiProducts.where((p) => p.name == v).firstOrNull;
                                    if (matched != null) {
                                      item.sku = matched.sku;
                                      if (matched.purchasePrice > 0) {
                                        item.cost = matched.purchasePrice.toStringAsFixed(0);
                                      }
                                      if (matched.taxPercentage > 0) {
                                        item.gst = '${matched.taxPercentage.toStringAsFixed(0)}%';
                                      }
                                    }
                                  });
                                }
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  );

                  final sku = _buildFormField(
                    label: 'SKU',
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: TextEditingController(text: item.sku),
                        onChanged: (val) => item.sku = val,
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
                        ),
                      ),
                    ),
                  );

                  final cost = _buildFormField(
                    label: 'Purchase Cost (₹)',
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: item.costController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
                        ),
                      ),
                    ),
                  );

                  final qty = _buildFormField(
                    label: 'Qty',
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: item.qtyController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
                        ),
                      ),
                    ),
                  );

                  final disc = _buildFormField(
                    label: 'Discount %',
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: item.discountController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
                        ),
                      ),
                    ),
                  );

                  final gst = _buildFormField(
                    label: 'GST %',
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: item.gst,
                          isExpanded: true,
                          icon: const Icon(LucideIcons.chevronDown, size: 11, color: Color(0xFF64748B)),
                          items: const [
                            DropdownMenuItem(value: '0%', child: Text('0%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '5%', child: Text('5%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '12%', child: Text('12%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '18%', child: Text('18%', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: '28%', child: Text('28%', style: TextStyle(fontSize: 11))),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => item.gst = v);
                            }
                          },
                        ),
                      ),
                    ),
                  );

                  if (constraints.maxWidth < 420) {
                    return Column(
                      children: [
                        Row(children: [Expanded(flex: 3, child: pName), const SizedBox(width: 8), Expanded(flex: 2, child: sku)]),
                        const SizedBox(height: 8),
                        Row(children: [Expanded(child: cost), const SizedBox(width: 8), Expanded(child: qty)]),
                        const SizedBox(height: 8),
                        Row(children: [Expanded(child: disc), const SizedBox(width: 8), Expanded(child: gst)]),
                      ],
                    );
                  }

                  if (isNarrow) {
                    return Column(
                      children: [
                        Row(children: [Expanded(flex: 3, child: pName), const SizedBox(width: 8), Expanded(flex: 2, child: sku)]),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: cost),
                            const SizedBox(width: 6),
                            Expanded(child: qty),
                            const SizedBox(width: 6),
                            Expanded(child: disc),
                            const SizedBox(width: 6),
                            Expanded(child: gst),
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(flex: 22, child: pName),
                      const SizedBox(width: 6),
                      Expanded(flex: 12, child: sku),
                      const SizedBox(width: 6),
                      Expanded(flex: 14, child: cost),
                      const SizedBox(width: 6),
                      Expanded(flex: 10, child: qty),
                      const SizedBox(width: 6),
                      Expanded(flex: 12, child: disc),
                      const SizedBox(width: 6),
                      Expanded(flex: 12, child: gst),
                      if (_rows.length > 1) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(LucideIcons.trash2, size: 15, color: Colors.red),
                          onPressed: () {
                            setState(() {
                              final removed = _rows.removeAt(idx);
                              removed.dispose();
                            });
                          },
                        ),
                      ],
                    ],
                  );
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPaymentModeAndSummary(double maxWidth) {
    final isNarrow = maxWidth < 550;

    final paymentModeSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PAYMENT MODE',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildPayModeBtn('Credit (Unpaid)'),
            _buildPayModeBtn('Cash'),
            _buildPayModeBtn('UPI'),
            _buildPayModeBtn('Bank'),
          ],
        ),
        const SizedBox(height: 14),
        _buildFormField(
          label: 'Paid Amount (₹)',
          child: SizedBox(
            height: 40,
            child: TextField(
              controller: _paidAmountController,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
              ),
            ),
          ),
        ),
      ],
    );

    final summarySection = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          _buildSummaryLine('Subtotal:', _formatIndianCurrencyAmount(_subtotal)),
          const SizedBox(height: 6),
          _buildSummaryLine('Total Discount:', '- ${_formatIndianCurrencyAmount(_totalDiscount)}', isRed: true),
          const SizedBox(height: 6),
          _buildSummaryLine('Input Tax (GST):', _formatIndianCurrencyAmount(_inputTaxGst)),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: Color(0xFFE2E8F0)),
          ),
          _buildSummaryLine('Grand Total Due:', _formatIndianCurrencyAmount(_grandTotal), isBold: true),
        ],
      ),
    );

    if (isNarrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          paymentModeSection,
          const SizedBox(height: 14),
          summarySection,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: paymentModeSection),
        const SizedBox(width: 16),
        Expanded(flex: 5, child: summarySection),
      ],
    );
  }

  Widget _buildPayModeBtn(String mode) {
    final isSelected = _paymentMode == mode;
    return InkWell(
      onTap: () => setState(() => _paymentMode = mode),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8.5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF166534) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF166534) : const Color(0xFFE2E8F0),
            width: 1.2,
          ),
        ),
        child: Text(
          mode,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryLine(String label, String value, {bool isRed = false, bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 13 : 11.5,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: isBold ? const Color(0xFF0F172A) : const Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 14.5 : 12,
            fontWeight: FontWeight.bold,
            color: isRed
                ? const Color(0xFFEF4444)
                : (isBold ? const Color(0xFF0F172A) : const Color(0xFF1E293B)),
          ),
        ),
      ],
    );
  }

  Widget _buildFormField({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
  }

  Widget _buildInput(TextEditingController controller, String hint) {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller,
        style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF166534))),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// RESPONSIVE FLOATING ACTION BUTTON (SPEED DIAL FOR MOBILE)
// ═════════════════════════════════════════════════════════════════════════════

class _ExpandableFab extends StatefulWidget {
  final VoidCallback onNewPO;
  final VoidCallback onNewBill;
  final VoidCallback onReturn;

  const _ExpandableFab({
    required this.onNewPO,
    required this.onNewBill,
    required this.onReturn,
  });

  @override
  State<_ExpandableFab> createState() => _ExpandableFabState();
}

class _ExpandableFabState extends State<_ExpandableFab> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 250),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _open = !_open;
      if (_open) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_open) ...[
          _buildFabOption('Purchase Return', LucideIcons.rotateCcw, const Color(0xFF7C3AED), () {
            _toggle();
            widget.onReturn();
          }),
          const SizedBox(height: 10),
          _buildFabOption('New Purchase Bill', LucideIcons.fileText, const Color(0xFF2563EB), () {
            _toggle();
            widget.onNewBill();
          }),
          const SizedBox(height: 10),
          _buildFabOption('New PO', LucideIcons.shoppingCart, const Color(0xFFE11D48), () {
            _toggle();
            widget.onNewPO();
          }),
          const SizedBox(height: 12),
        ],
        FloatingActionButton(
          onPressed: _toggle,
          backgroundColor: const Color(0xFF166534),
          foregroundColor: Colors.white,
          elevation: 4,
          child: AnimatedRotation(
            turns: _open ? 0.125 : 0.0,
            duration: const Duration(milliseconds: 250),
            child: const Icon(LucideIcons.plus, size: 24),
          ),
        ),
      ],
    );
  }

  Widget _buildFabOption(String label, IconData icon, Color color, VoidCallback onTap) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          height: 44,
          child: FloatingActionButton(
            heroTag: null,
            onPressed: onTap,
            backgroundColor: color,
            foregroundColor: Colors.white,
            elevation: 3,
            child: Icon(icon, size: 18),
          ),
        ),
      ],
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
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(_StickyTabNavDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

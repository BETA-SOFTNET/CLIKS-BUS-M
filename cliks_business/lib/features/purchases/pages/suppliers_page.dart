import 'dart:convert';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pagination_footer.dart';
import '../../../widgets/app_ui_kit.dart';
import '../suppliers/models/supplier_models.dart';
import '../suppliers/providers/supplier_state_provider.dart';
import '../suppliers/utils/supplier_form_validators.dart';

// ─── Data Models ─────────────────────────────────────────────────────────────

class _SupplierModel {
  String id;
  String name;
  String company;
  String code;
  String contactPerson;
  String supplierType;
  String phone;
  String email;
  String gstin;
  String pan;
  String address;
  double creditLimit;
  String paymentTerms;
  double runningPayable;
  bool isAdvance;
  String status;
  String statusSubtitle;
  bool isRegistered;
  double totalProcured;

  _SupplierModel({
    required this.id,
    required this.name,
    this.company = '',
    required this.code,
    required this.contactPerson,
    this.supplierType = 'Local Supplier',
    required this.phone,
    required this.email,
    required this.gstin,
    required this.pan,
    this.address = '',
    this.creditLimit = 0.0,
    this.paymentTerms = 'Net 30',
    required this.runningPayable,
    this.isAdvance = false,
    this.status = 'ACTIVE',
    this.statusSubtitle = 'Active Vendor',
    this.isRegistered = true,
    this.totalProcured = 0.0,
  });
}

class _LedgerEntry {
  final String date;
  final String description;
  final double? debit;
  final double? credit;
  final double runningBalance;

  _LedgerEntry({
    required this.date,
    required this.description,
    this.debit,
    this.credit,
    required this.runningBalance,
  });
}

// ─── Currency Formatter ──────────────────────────────────────────────────────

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

// ─── Main Suppliers Page ────────────────────────────────────────────────────

class SuppliersPage extends ConsumerStatefulWidget {
  const SuppliersPage({super.key});

  @override
  ConsumerState<SuppliersPage> createState() => _SuppliersPageState();
}

class _SuppliersPageState extends ConsumerState<SuppliersPage> {
  int _activeTab = 0; // 0: Master Base, 1: Ledger Statements, 2: Aging & Reminders

  // Filter & Search state
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _ledgerSearchController = TextEditingController();
  String _selectedSort = 'Sort: Newest First';
  String _selectedStatus = 'Status: All';
  String _selectedType = 'Type: All';
  String _selectedBalanceFilter = 'Balance: All';
  String _ledgerBalanceFilter = 'Balance: All';

  int _suppliersPage = 0;
  int _ledgerPage = 0;

  _SupplierModel _mapRecord(SupplierRecord r) {
    return _SupplierModel(
      id: r.id,
      name: r.name,
      company: r.company,
      code: r.displayCode,
      contactPerson: r.contactPerson.isNotEmpty ? r.contactPerson : r.name,
      supplierType: r.supplierType,
      phone: r.phone.isNotEmpty ? r.phone : '—',
      email: r.email.isNotEmpty ? r.email : '—',
      gstin: r.gstin.isNotEmpty ? r.gstin : 'Unregistered',
      pan: r.pan.isNotEmpty ? r.pan : 'N/A',
      address: r.address,
      creditLimit: r.creditLimit,
      paymentTerms: r.paymentTerms,
      runningPayable: r.hasAdvance ? r.advanceOutflowAmount : r.payableDueAmount,
      isAdvance: r.hasAdvance,
      status: r.displayStatus,
      statusSubtitle: r.displayStatusSubtitle,
      isRegistered: r.isRegisteredGstin,
      totalProcured: r.totalProcured,
    );
  }

  List<_SupplierModel> get _suppliers =>
      ref.read(supplierStateProvider).suppliers.data.map(_mapRecord).toList();

  _SupplierModel? get _selectedLedgerSupplier {
    final rec = ref.read(supplierStateProvider).selectedLedgerSupplier;
    return rec == null ? null : _mapRecord(rec);
  }

  List<_LedgerEntry> get _selectedLedgerEntries {
    final resp = ref.read(supplierStateProvider).ledger.data;
    if (resp == null) return const [];
    return resp.entries
        .map(
          (e) => _LedgerEntry(
            date: e.date,
            description: e.description,
            debit: e.debit,
            credit: e.credit,
            runningBalance: e.runningBalance,
          ),
        )
        .toList();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(supplierStateProvider.notifier).initializeIfNeeded();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _ledgerSearchController.dispose();
    super.dispose();
  }

  // ─── Filtered Suppliers Helper ─────────────────────────────────────────────

  List<_SupplierModel> get _filteredSuppliers {
    final query = _searchController.text.trim().toLowerCase();
    var list = _suppliers.where((s) {
      final matchesQuery = query.isEmpty ||
          s.name.toLowerCase().contains(query) ||
          s.company.toLowerCase().contains(query) ||
          s.code.toLowerCase().contains(query) ||
          s.contactPerson.toLowerCase().contains(query) ||
          s.phone.toLowerCase().contains(query) ||
          s.email.toLowerCase().contains(query) ||
          s.gstin.toLowerCase().contains(query) ||
          s.pan.toLowerCase().contains(query);

      final stUpper = s.status.toUpperCase();
      final matchesStatus = _selectedStatus == 'Status: All' ||
          (_selectedStatus == 'Status: Connected' && stUpper == 'CONNECTED') ||
          (_selectedStatus == 'Status: Active' && stUpper != 'INACTIVE') ||
          (_selectedStatus == 'Status: Inactive' && stUpper == 'INACTIVE');

      final matchesType = _selectedType == 'Type: All' ||
          (_selectedType == 'Type: Registered' && s.isRegistered) ||
          (_selectedType == 'Type: Unregistered' && !s.isRegistered);

      final matchesBalance = _selectedBalanceFilter == 'Balance: All' ||
          (_selectedBalanceFilter == 'Balance: Outstanding' && !s.isAdvance && s.runningPayable > 0) ||
          (_selectedBalanceFilter == 'Balance: Advance' && s.isAdvance && s.runningPayable > 0) ||
          (_selectedBalanceFilter == 'Balance: Zero' && s.runningPayable == 0);

      return matchesQuery && matchesStatus && matchesType && matchesBalance;
    }).toList();

    if (_selectedSort == 'Sort: Oldest First') {
      list = list.reversed.toList();
    } else if (_selectedSort == 'Sort: Name A-Z') {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (_selectedSort == 'Sort: Name Z-A') {
      list.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    } else if (_selectedSort == 'Sort: Highest Payable') {
      list.sort((a, b) => b.runningPayable.compareTo(a.runningPayable));
    } else if (_selectedSort == 'Sort: Lowest Payable') {
      list.sort((a, b) => a.runningPayable.compareTo(b.runningPayable));
    } else if (_selectedSort == 'Sort: Highest Credit Limit') {
      list.sort((a, b) => b.creditLimit.compareTo(a.creditLimit));
    }

    return list;
  }

  List<_SupplierModel> get _filteredLedgerSuppliers {
    final query = _ledgerSearchController.text.trim().toLowerCase();
    return _suppliers.where((s) {
      final matchesQuery = query.isEmpty ||
          s.name.toLowerCase().contains(query) ||
          s.code.toLowerCase().contains(query) ||
          s.gstin.toLowerCase().contains(query) ||
          s.phone.toLowerCase().contains(query);
      final matchesBalance = _ledgerBalanceFilter == 'Balance: All' ||
          (_ledgerBalanceFilter == 'Balance: Outstanding' && !s.isAdvance && s.runningPayable > 0) ||
          (_ledgerBalanceFilter == 'Balance: Advance' && s.isAdvance && s.runningPayable > 0) ||
          (_ledgerBalanceFilter == 'Balance: Zero' && s.runningPayable == 0);
      return matchesQuery && matchesBalance;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(supplierStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 900;
    final isDesktop = !isMobile || screenWidth >= 900 || AppColors.isDesktopPlatform(context);

    if (isDesktop) {
      return _buildDesktopView(screenWidth, isMobile);
    }

    // ─── MOBILE OS REDESIGNED VIEW (Matching Reports / Barcode / Marketing) ───
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      floatingActionButton: isMobile && _activeTab == 0
          ? Padding(
              padding: const EdgeInsets.only(bottom: 76),
              child: FloatingActionButton(
                onPressed: _showRegisterSupplierDialog,
                backgroundColor: const Color(0xFF166534),
                elevation: 4,
                child: const Icon(LucideIcons.plus, color: Colors.white, size: 22),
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
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
              // 1. TOP HEADER (Suppliers Master Suite + Action Buttons)
              _buildHeader(isMobile),

              const SizedBox(height: 18),

              // 2. METRIC STAT CARDS (4 cards in responsive row/grid)
              _buildMetricCards(screenWidth),

              const SizedBox(height: 20),

              // 3. SEGMENTED NAVIGATION TABS (Master Base, Ledger, Aging)
              _buildSegmentedTabs(isMobile),

              const SizedBox(height: 16),

              // 4. MAIN ACTIVE TAB CONTENT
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
                      child: const Icon(LucideIcons.users, color: Colors.white, size: 14),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'SUPPLIERS & VENDORS',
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
                    Icon(LucideIcons.checkCircle2, size: 13, color: Colors.greenAccent.shade100),
                    const SizedBox(width: 4),
                    Text(
                      'ACTIVE',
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

          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: Text(
                  'Suppliers Master Suite',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isMobile ? 16 : 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Download Suppliers (CSV)',
                onPressed: _handleExportSuppliersCsv,
                icon: const Icon(LucideIcons.download, size: 15, color: Colors.white),
                style: IconButton.styleFrom(
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  padding: const EdgeInsets.all(6),
                  minimumSize: const Size(30, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                onPressed: _showBulkImportDialog,
                icon: const Icon(LucideIcons.uploadCloud, size: 12, color: Colors.white),
                label: const Text(
                  'Import CSV',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 4 Stat Chips inside hero card
          Builder(
            builder: (context) {
              final sState = ref.watch(supplierStateProvider);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildHeroChip('OUTSTANDING PAYABLES', _formatIndianCurrency(sState.outstandingPayables), isMobile),
                    const SizedBox(width: 8),
                    _buildHeroChip('ADVANCE OUTFLOWS', _formatIndianCurrency(sState.advanceOutflows), isMobile),
                    const SizedBox(width: 8),
                    _buildHeroChip('TOTAL PROCURED', _formatIndianCurrency(sState.totalProcuredValue), isMobile),
                    const SizedBox(width: 8),
                    _buildHeroChip('REGISTERED SUPPLIERS', '${sState.registeredSuppliersCount}', isMobile),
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
    final tabs = [
      (label: 'Suppliers Master Base', icon: LucideIcons.users),
      (label: 'Running Ledger Statements', icon: LucideIcons.fileText),
      (label: 'Payables Aging & Reminders', icon: LucideIcons.alertTriangle),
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
  // 1. TOP HEADER (Suppliers Master Suite)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildHeader(bool isMobile) {
    final titleBlock = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFE11D48), // Pink/Magenta header icon badge
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Icon(LucideIcons.users, size: 22, color: Colors.white),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Suppliers Master Suite',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Manage vendor demographics, credit limits, purchase ledgers, and outward payables aging summaries.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.grey.shade600,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final sState = ref.watch(supplierStateProvider);
    final actionButtons = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        // Download Suppliers (CSV) Button (GET /suppliers/export)
        OutlinedButton.icon(
          onPressed: _handleExportSuppliersCsv,
          icon: const Icon(LucideIcons.download, size: 14, color: Color(0xFF334155)),
          label: const Text(
            'Download Suppliers (CSV)',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),

        // Bulk Import (CSV) Button
        OutlinedButton.icon(
          onPressed: _showBulkImportDialog,
          icon: const Icon(LucideIcons.uploadCloud, size: 14, color: Color(0xFF334155)),
          label: const Text(
            'Bulk Import (CSV)',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),

        // Reload / Refresh Button
        OutlinedButton.icon(
          onPressed: sState.suppliers.isLoading
              ? null
              : () => ref.read(supplierStateProvider.notifier).refreshAll(),
          icon: const Icon(LucideIcons.refreshCw, size: 14, color: Color(0xFF334155)),
          label: Text(
            sState.suppliers.isLoading ? 'Syncing...' : 'Refresh',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),

        // + Register New Supplier Button
        ElevatedButton.icon(
          onPressed: _showRegisterSupplierDialog,
          icon: const Icon(LucideIcons.plus, size: 14, color: Colors.white),
          label: const Text(
            'Register New Supplier',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFE11D48), // Pink/Magenta primary
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );

    if (isMobile) {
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
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(flex: 5, child: titleBlock),
        const SizedBox(width: 16),
        Flexible(
          flex: 7,
          child: Align(
            alignment: Alignment.centerRight,
            child: actionButtons,
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 2. METRIC STAT CARDS
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildMetricCards(double screenWidth) {
    final sState = ref.watch(supplierStateProvider);
    // 4 metric cards driven strictly by API state
    final card1 = _buildSingleMetricCard(
      title: 'OUTSTANDING PAYABLES',
      value: _formatIndianCurrency(sState.outstandingPayables),
      icon: LucideIcons.trendingUp,
      iconColor: const Color(0xFFE11D48),
      iconBg: const Color(0xFFFFE4E6),
    );

    final card2 = _buildSingleMetricCard(
      title: 'ADVANCE SUPPLIER OUTFLOWS',
      value: _formatIndianCurrency(sState.advanceOutflows),
      icon: LucideIcons.checkCircle2,
      iconColor: const Color(0xFF16A34A),
      iconBg: const Color(0xFFDCFCE7),
    );

    final card3 = _buildSingleMetricCard(
      title: 'TOTAL PROCURED VALUE',
      value: _formatIndianCurrency(sState.totalProcuredValue),
      icon: LucideIcons.layers,
      iconColor: const Color(0xFF2563EB),
      iconBg: const Color(0xFFDBEAFE),
    );

    final card4 = _buildSingleMetricCard(
      title: 'REGISTERED SUPPLIERS',
      value: '${sState.registeredSuppliersCount}',
      icon: LucideIcons.users,
      iconColor: const Color(0xFF7C3AED),
      iconBg: const Color(0xFFF3E8FF),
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

        // Mobile: 2x2 compact grid with FittedBox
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
            color: Colors.black.withValues(alpha: 0.02),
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
            label: 'Suppliers Master Base',
            icon: LucideIcons.users,
            activeColor: const Color(0xFFE11D48), // Pink
          ),
          const SizedBox(width: 8),
          _buildTabPill(
            index: 1,
            label: 'Running Ledger Statements',
            icon: LucideIcons.fileText,
            activeColor: const Color(0xFF2563EB), // Blue
          ),
          const SizedBox(width: 8),
          _buildTabPill(
            index: 2,
            label: 'Payables Aging & Reminders',
            icon: LucideIcons.alertTriangle,
            activeColor: const Color(0xFF7C3AED), // Purple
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
                      color: activeColor.withValues(alpha: 0.25),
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
    switch (_activeTab) {
      case 0:
        return _buildSuppliersMasterBaseTab(screenWidth);
      case 1:
        return _buildRunningLedgerTab(screenWidth);
      case 2:
        return _buildAgingAndRemindersTab(screenWidth);
      default:
        return const SizedBox.shrink();
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // TAB 0: SUPPLIERS MASTER BASE - Image 1
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildSuppliersMasterBaseTab(double screenWidth) {
    final filtered = _filteredSuppliers;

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
          // Filter & Search Toolbar (Image 1)
          Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 780;

                final searchBox = SizedBox(
                  height: 42,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() {}),
                    style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      hintText: 'Search suppliers, company or contact pe...',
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

                final sortDropdown = _buildFilterDropdown(
                  value: _selectedSort,
                  items: const [
                    'Sort: Newest First',
                    'Sort: Oldest First',
                    'Sort: Name A-Z',
                    'Sort: Name Z-A',
                    'Sort: Highest Payable',
                    'Sort: Lowest Payable',
                    'Sort: Highest Credit Limit',
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedSort = val);
                  },
                );

                final statusDropdown = _buildFilterDropdown(
                  value: _selectedStatus,
                  items: const ['Status: All', 'Status: Connected', 'Status: Active', 'Status: Inactive'],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedStatus = val);
                  },
                );

                final typeDropdown = _buildFilterDropdown(
                  value: _selectedType,
                  items: const ['Type: All', 'Type: Registered', 'Type: Unregistered'],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedType = val);
                  },
                );

                final balanceDropdown = _buildFilterDropdown(
                  value: _selectedBalanceFilter,
                  items: const ['Balance: All', 'Balance: Outstanding', 'Balance: Advance', 'Balance: Zero'],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedBalanceFilter = val);
                  },
                );

                if (isNarrow) {
                  final activeFiltersCount =
                      (_selectedSort != 'Sort: Newest First' ? 1 : 0) +
                      (_selectedStatus != 'Status: All' ? 1 : 0) +
                      (_selectedType != 'Type: All' ? 1 : 0) +
                      (_selectedBalanceFilter != 'Balance: All' ? 1 : 0);

                  return Row(
                    children: [
                      Expanded(child: searchBox),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => _openMobileFiltersSheet(context),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: activeFiltersCount > 0
                                ? const Color(0xFFECFDF5)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: activeFiltersCount > 0
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.slidersHorizontal,
                                size: 16,
                                color: activeFiltersCount > 0
                                    ? const Color(0xFF166534)
                                    : const Color(0xFF475569),
                              ),
                              if (activeFiltersCount > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF166534),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$activeFiltersCount',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: searchBox),
                    const SizedBox(width: 12),
                    sortDropdown,
                    const SizedBox(width: 8),
                    statusDropdown,
                    const SizedBox(width: 8),
                    typeDropdown,
                    const SizedBox(width: 8),
                    balanceDropdown,
                  ],
                );
              },
            ),
          ),

          if (ref.watch(supplierStateProvider).suppliers.isLoading)
            const LinearProgressIndicator(minHeight: 2, color: Color(0xFFE11D48)),
          if (ref.watch(supplierStateProvider).suppliers.hasError)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.circleAlert, size: 16, color: Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ref.watch(supplierStateProvider).suppliers.error ?? 'Failed to load suppliers.',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.read(supplierStateProvider.notifier).fetchSuppliers(force: true),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),

          // Responsive Data Table (Image 1)
          if (screenWidth < 768 && !AppColors.isDesktopPlatform(context))
            _buildMobileSuppliersCardList(paginateItems(filtered, _suppliersPage))
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final tableWidth = math.max(constraints.maxWidth, 1100.0);

                return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: tableWidth,
                  child: Column(
                    children: [
                      // Table Header (Image 1)
                      _buildSuppliersTableHeader(),

                      // Table Rows
                      if (filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 20),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(LucideIcons.users, size: 36, color: Color(0xFF94A3B8)),
                                const SizedBox(height: 12),
                                const Text(
                                  'No matching suppliers found',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Try searching with a different keyword or reset filters.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...paginateItems(filtered, _suppliersPage).map((s) => _buildSupplierTableRow(s)),
                    ],
                  ),
                ),
              );
            },
          ),

          if (filtered.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: PaginationFooter(
                totalItems: filtered.length,
                currentPage: _suppliersPage,
                itemLabel: 'suppliers',
                onPageChanged: (p) => setState(() => _suppliersPage = p),
              ),
            ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }

  void _openMobileFiltersSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filter & Sort Suppliers',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _selectedSort = 'Sort: Newest First';
                              _selectedStatus = 'Status: All';
                              _selectedType = 'Type: All';
                              _selectedBalanceFilter = 'Balance: All';
                            });
                            setSheetState(() {});
                          },
                          child: const Text(
                            'Reset',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildFilterDropdown(
                      value: _selectedSort,
                      isExpanded: true,
                      items: const [
                        'Sort: Newest First',
                        'Sort: Oldest First',
                        'Sort: Name A-Z',
                        'Sort: Name Z-A',
                        'Sort: Highest Payable',
                        'Sort: Lowest Payable',
                        'Sort: Highest Credit Limit',
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedSort = val);
                          setSheetState(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    _buildFilterDropdown(
                      value: _selectedStatus,
                      isExpanded: true,
                      items: const [
                        'Status: All',
                        'Status: Connected',
                        'Status: Active',
                        'Status: Inactive',
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedStatus = val);
                          setSheetState(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    _buildFilterDropdown(
                      value: _selectedType,
                      isExpanded: true,
                      items: const [
                        'Type: All',
                        'Type: Registered',
                        'Type: Unregistered',
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedType = val);
                          setSheetState(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    _buildFilterDropdown(
                      value: _selectedBalanceFilter,
                      isExpanded: true,
                      items: const [
                        'Balance: All',
                        'Balance: Outstanding',
                        'Balance: Advance',
                        'Balance: Zero',
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedBalanceFilter = val);
                          setSheetState(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF166534),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Apply Filters',
                        style: TextStyle(fontWeight: FontWeight.w700),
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

  Widget _buildFilterDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    bool isExpanded = false,
  }) {
    return Container(
      height: isExpanded ? 38 : 42,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        color: Colors.white,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          isExpanded: isExpanded,
          iconSize: 16,
          icon: const Icon(LucideIcons.chevronDown, size: 14, color: Color(0xFF64748B)),
          style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
          selectedItemBuilder: (context) {
            return items.map((it) {
              return ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isExpanded ? 240 : 150),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(it, overflow: TextOverflow.ellipsis, maxLines: 1),
                ),
              );
            }).toList();
          },
          items: items.map((it) => DropdownMenuItem(value: it, child: Text(it, overflow: TextOverflow.ellipsis))).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildSuppliersTableHeader() {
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
          _buildThFlex('SUPPLIER DETAILS', flex: 20, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('CONTACT', flex: 20, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('GST & PAN', flex: 18, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('CREDIT LIMITS', flex: 15, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('RUNNING PAYABLE', flex: 17, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('STATUS', flex: 15, withFilter: true),
          const SizedBox(width: 8),
          _buildThFlex('ACTIONS', flex: 12, alignment: Alignment.centerRight),
        ],
      ),
    );
  }

  Widget _buildSupplierTableRow(_SupplierModel s) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          // 1. SUPPLIER DETAILS (Avatar, Name, Code)
          Expanded(
            flex: 20,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFDCFCE7)),
                  ),
                  child: const Center(
                    child: Icon(LucideIcons.user, size: 18, color: Color(0xFF16A34A)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Code: ${s.code} | Contact: ${s.contactPerson}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // 2. CONTACT (Phone, Email)
          Expanded(
            flex: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.phone,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 3),
                Text(
                  s.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // 3. GST & PAN
          Expanded(
            flex: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.gstin,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 3),
                Text(
                  s.pan.isEmpty ? 'PAN: N/A' : 'PAN: ${s.pan}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // 4. CREDIT LIMITS
          Expanded(
            flex: 15,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Limit: ${_formatIndianCurrency(s.creditLimit)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 3),
                Text(
                  'Terms: ${s.paymentTerms}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // 5. RUNNING PAYABLE (Red for payable, Green for advance)
          Expanded(
            flex: 17,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.isAdvance
                      ? '${_formatIndianCurrency(s.runningPayable)} (Adv)'
                      : _formatIndianCurrency(s.runningPayable),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: s.isAdvance ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // 6. STATUS (Connected badge)
          Expanded(
            flex: 15,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    s.status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF16A34A),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  s.statusSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // 7. ACTIONS (View Ledger, Pay, Chat, Edit & Delete Icon buttons)
          Expanded(
            flex: 12,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Tooltip(
                      message: 'View Ledger',
                      child: InkWell(
                        onTap: () {
                          ref.read(supplierStateProvider.notifier).selectLedgerSupplier(s.id, force: true);
                          setState(() => _activeTab = 1);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: const Icon(LucideIcons.fileText, size: 14, color: Color(0xFF16A34A)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Tooltip(
                      message: 'Record Payment',
                      child: InkWell(
                        onTap: () => _showRecordPaymentDialog(s),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: const Icon(LucideIcons.wallet, size: 14, color: Color(0xFF2563EB)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    // Edit Button
                    Tooltip(
                      message: 'Edit Supplier',
                      child: InkWell(
                        onTap: () => _showEditSupplierDialog(s),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Icon(LucideIcons.pencil, size: 14, color: Color(0xFF64748B)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    // Delete Button
                    Tooltip(
                      message: 'Delete Supplier',
                      child: InkWell(
                        onTap: () => _showDeleteSupplierDialog(s),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFECDD3)),
                          ),
                          child: const Icon(LucideIcons.trash2, size: 14, color: Color(0xFFEF4444)),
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

  Widget _buildMobileSuppliersCardList(List<_SupplierModel> items) {
    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        child: Column(
          children: const [
            Icon(LucideIcons.users, size: 36, color: Color(0xFF94A3B8)),
            SizedBox(height: 8),
            Text(
              'No suppliers found',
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
        final s = items[index];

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
              // Top Row: Avatar + Name/Code + Edit/Delete Actions
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFDCFCE7)),
                    ),
                    child: const Center(
                      child: Icon(LucideIcons.user, size: 18, color: Color(0xFF16A34A)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Color(0xFF0F172A),
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Code: ${s.code} | Contact: ${s.contactPerson}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () => _showEditSupplierDialog(s),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Icon(LucideIcons.pencil, size: 13, color: Color(0xFF64748B)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => _showDeleteSupplierDialog(s),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFECDD3)),
                          ),
                          child: const Icon(LucideIcons.trash2, size: 13, color: Color(0xFFEF4444)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Contact row
              Row(
                children: [
                  const Icon(LucideIcons.phone, size: 11, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Text(s.phone, style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
                  const SizedBox(width: 12),
                  const Icon(LucideIcons.mail, size: 11, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      s.email,
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Taxes & Terms
              Wrap(
                spacing: 10,
                runSpacing: 2,
                children: [
                  Text('GSTIN: ${s.gstin}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                  Text(s.pan.isEmpty ? 'PAN: N/A' : 'PAN: ${s.pan}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                  Text('Terms: ${s.paymentTerms}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                ],
              ),
              const SizedBox(height: 8),

              // Financial stats & Status strip
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('CREDIT LIMIT', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF64748B)), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          Text(
                            _formatIndianCurrency(s.creditLimit),
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('RUNNING PAYABLE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF64748B)), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          Text(
                            s.isAdvance
                                ? '${_formatIndianCurrency(s.runningPayable)} (Adv)'
                                : _formatIndianCurrency(s.runningPayable),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: s.isAdvance ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              s.status,
                              style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (s.statusSubtitle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              s.statusSubtitle,
                              style: const TextStyle(fontSize: 9, color: Color(0xFF64748B)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Bottom Action Buttons (View Ledger, Pay, Edit, Delete)
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _showRecordPaymentDialog(s),
                    icon: const Icon(LucideIcons.wallet, size: 12, color: Color(0xFF2563EB)),
                    label: const Text(
                      'Pay',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFBFDBFE)),
                      backgroundColor: const Color(0xFFEFF6FF),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      ref.read(supplierStateProvider.notifier).selectLedgerSupplier(s.id);
                      setState(() => _activeTab = 1);
                    },
                    icon: const Icon(LucideIcons.fileText, size: 12, color: Color(0xFF16A34A)),
                    label: const Text(
                      'View Ledger',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFBBF7D0)),
                      backgroundColor: const Color(0xFFF0FDF4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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

  Widget _buildMobileLedgerEntriesCardList(List<_LedgerEntry> items) {
    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        child: Column(
          children: const [
            Icon(LucideIcons.bookOpen, size: 36, color: Color(0xFF94A3B8)),
            SizedBox(height: 8),
            Text(
              'No ledger entries found',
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
        final entry = items[index];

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
              // Top Row: Date & Running Balance
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      entry.date,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF16A34A)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Bal: ${_formatIndianCurrency(entry.runningBalance)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Description
              Text(
                entry.description,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 8),

              // Debit & Credit row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Debit: ${entry.debit != null ? _formatIndianCurrency(entry.debit!) : '-'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: entry.debit != null ? const Color(0xFFDC2626) : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Credit: ${entry.credit != null ? _formatIndianCurrency(entry.credit!) : '-'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: entry.credit != null ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                      ),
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

  // ───────────────────────────────────────────────────────────────────────────
  // TAB 1: RUNNING LEDGER STATEMENTS - Images 2 & 3
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildRunningLedgerTab(double screenWidth) {
    final isMobile = screenWidth < 900;
    final sState = ref.watch(supplierStateProvider);
    final ledgerSuppliers = _filteredLedgerSuppliers;
    final selectedSupplier = _selectedLedgerSupplier;
    final entries = _selectedLedgerEntries;

    final leftSidebar = Container(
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
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Select Supplier',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${ledgerSuppliers.length}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: TextField(
              controller: _ledgerSearchController,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                hintText: 'Search name, code, GST or phone...',
                hintStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(LucideIcons.search, size: 14, color: Color(0xFF94A3B8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _buildFilterDropdown(
            value: _ledgerBalanceFilter,
            items: const ['Balance: All', 'Balance: Outstanding', 'Balance: Advance', 'Balance: Zero'],
            onChanged: (v) {
              if (v != null) setState(() => _ledgerBalanceFilter = v);
            },
          ),
          const SizedBox(height: 14),
          if (ledgerSuppliers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No matching suppliers.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            ...ledgerSuppliers.map((s) {
              final isSelected = selectedSupplier?.id == s.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () {
                    ref.read(supplierStateProvider.notifier).selectLedgerSupplier(s.id, force: true);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFF8FAFC) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                s.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              s.code,
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Tel: ${s.phone} | Limit: ${_formatIndianCurrency(s.creditLimit)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                s.isAdvance
                                    ? 'Payable: -${_formatIndianCurrency(s.runningPayable)}'
                                    : 'Payable: ${_formatIndianCurrency(s.runningPayable)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: s.isAdvance ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                                ),
                              ),
                            ),
                            if (s.status == 'CONNECTED')
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'Cliks Linked',
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );

    final rightStatement = Container(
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
      child: selectedSupplier == null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 20),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.fileText,
                      size: 48,
                      color: Colors.grey.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Select a supplier from the left sidebar to view their full statement ledger.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 620;

                      final titlePart = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Statement of Account: ${selectedSupplier.name}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Code: ${selectedSupplier.code} | GSTIN: ${selectedSupplier.gstin} | Contact: ${selectedSupplier.phone}',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      );

                      final buttonsPart = Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          // Record Payment (POST /suppliers/:id/payments)
                          ElevatedButton.icon(
                            onPressed: sState.isSubmitting
                                ? null
                                : () => _showRecordPaymentDialog(selectedSupplier),
                            icon: const Icon(LucideIcons.wallet, size: 14),
                            label: const Text(
                              'Record Payment',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF166534),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),

                          // Auto-Trigger Alert (POST /suppliers/:id/balance-alert)
                          OutlinedButton.icon(
                            onPressed: sState.isSubmitting
                                ? null
                                : () => _handleAutoTriggerAlert(selectedSupplier),
                            icon: const Icon(LucideIcons.zap, size: 14, color: Color(0xFF2563EB)),
                            label: const Text(
                              '⚡ Auto-Trigger Alert',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: const Color(0xFFEFF6FF),
                              side: const BorderSide(color: Color(0xFFBFDBFE)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),

                          // WhatsApp Remind (Manual) via POST /suppliers/:id/balance-alert
                          OutlinedButton.icon(
                            onPressed: sState.isSubmitting
                                ? null
                                : () => _sendInstantWhatsApp(selectedSupplier),
                            icon: const Icon(LucideIcons.smartphone, size: 14, color: Color(0xFF16A34A)),
                            label: const Text(
                              'WhatsApp Remind (Manual)',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: const Color(0xFFF0FDF4),
                              side: const BorderSide(color: Color(0xFF86EFAC)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),

                          // Email Remind (POST /suppliers/:id/send-email)
                          OutlinedButton.icon(
                            onPressed: sState.isSubmitting
                                ? null
                                : () => _handleSendEmailReminder(selectedSupplier),
                            icon: const Icon(LucideIcons.mail, size: 14, color: Color(0xFF7C3AED)),
                            label: const Text(
                              'Send Email',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF7C3AED)),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: const Color(0xFFF5F3FF),
                              side: const BorderSide(color: Color(0xFFDDD6FE)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),

                          // Supplier Chat (GET/POST /suppliers/:id/chats)
                          OutlinedButton.icon(
                            onPressed: () => _openSupplierChatDialog(selectedSupplier),
                            icon: const Icon(LucideIcons.messageSquare, size: 14, color: Color(0xFF0F172A)),
                            label: const Text(
                              'Chat',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),

                          // Export Statement PDF / Copy CSV
                          OutlinedButton.icon(
                            onPressed: () => _handleExportStatement(selectedSupplier, entries),
                            icon: const Icon(LucideIcons.download, size: 14, color: Color(0xFF475569)),
                            label: const Text(
                              'Export Statement PDF',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ],
                      );

                      if (isNarrow || constraints.maxWidth < 760) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            titlePart,
                            const SizedBox(height: 12),
                            buttonsPart,
                          ],
                        );
                      }

                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: titlePart),
                          const SizedBox(width: 12),
                          Flexible(child: buttonsPart),
                        ],
                      );
                    },
                  ),
                ),

                if (sState.ledger.isLoading)
                  const LinearProgressIndicator(minHeight: 2, color: Color(0xFF2563EB)),

                if (sState.ledger.hasError)
                  Container(
                    margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.circleAlert, size: 16, color: Color(0xFFDC2626)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            sState.ledger.error ?? 'Failed to load supplier ledger.',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref
                              .read(supplierStateProvider.notifier)
                              .fetchSupplierLedger(selectedSupplier.id, force: true),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),

                // Statement Ledger Table / Empty State
                if (!sState.ledger.isLoading && !sState.ledger.hasError && entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48, horizontal: 20),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.bookOpen, size: 36, color: Color(0xFF94A3B8)),
                          SizedBox(height: 10),
                          Text(
                            'No ledger entries found for this supplier',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (screenWidth < 768 && !AppColors.isDesktopPlatform(context))
                  _buildMobileLedgerEntriesCardList(paginateItems(entries, _ledgerPage))
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final tableWidth = math.max(constraints.maxWidth, 720.0);

                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: SizedBox(
                          width: tableWidth,
                          child: Column(
                            children: [
                              Container(
                                height: 42,
                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF8FAFC),
                                  border: Border(
                                    top: BorderSide(color: Color(0xFFE2E8F0)),
                                    bottom: BorderSide(color: Color(0xFFE2E8F0)),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Expanded(flex: 18, child: Text('Date', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))),
                                    Expanded(flex: 28, child: Text('Description / Ref No.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))),
                                    Expanded(flex: 18, child: Text('Debit (₹)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))),
                                    Expanded(flex: 18, child: Text('Credit (₹)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))),
                                    Expanded(flex: 18, child: Align(alignment: Alignment.centerRight, child: Text('Running Balance (₹)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))))),
                                  ],
                                ),
                              ),
                              ...paginateItems(entries, _ledgerPage).map((entry) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                                  decoration: const BoxDecoration(
                                    border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 18,
                                        child: Text(
                                          entry.date,
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF16A34A)),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 28,
                                        child: Text(
                                          entry.description,
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 18,
                                        child: Text(
                                          entry.debit != null ? _formatIndianCurrency(entry.debit!) : '-',
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626)),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 18,
                                        child: Text(
                                          entry.credit != null ? _formatIndianCurrency(entry.credit!) : '-',
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 18,
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            _formatIndianCurrency(entry.runningBalance),
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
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
                if (entries.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: PaginationFooter(
                      totalItems: entries.length,
                      currentPage: _ledgerPage,
                      itemLabel: 'entries',
                      onPageChanged: (p) => setState(() => _ledgerPage = p),
                    ),
                  ),
                const SizedBox(height: 12),
              ],
            ),
    );

    if (isMobile) {
      return Column(
        children: [
          leftSidebar,
          const SizedBox(height: 16),
          rightStatement,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 320, child: leftSidebar),
        const SizedBox(width: 16),
        Expanded(child: rightStatement),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // TAB 2: PAYABLES AGING & REMINDERS - Image 4
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildAgingAndRemindersTab(double screenWidth) {
    final isMobile = screenWidth < 900;
    final sState = ref.watch(supplierStateProvider);
    final aging = sState.agingSummary;
    final shares = sState.procurementShares;
    final overdueSuppliers = _suppliers.where((s) => !s.isAdvance && s.runningPayable > 0).toList();

    // Left Column: Aging Breakdown & Procurement Shares
    final leftCol = Column(
      children: [
        // Outstanding Payables Aging Breakdown
        Container(
          padding: const EdgeInsets.all(20),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Outstanding Payables Aging Breakdown',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              Text(
                sState.purchases.isLoading
                    ? 'Calculating from unpaid purchase due dates...'
                    : 'Derived from unpaid purchase invoices by due date (${sState.purchases.data.length} records).',
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),

              // Bucket 1: 0–30 Days (Rose card)
              _buildAgingBucketItem(
                label: '0–30 Days Overdue Bucket',
                amount: _formatIndianCurrency(aging.bucket0To30),
                bgColor: const Color(0xFFFFF1F2),
                borderColor: const Color(0xFFFECDD3),
                textColor: const Color(0xFFDC2626),
              ),
              const SizedBox(height: 12),

              // Bucket 2: 31–60 Days (Amber card)
              _buildAgingBucketItem(
                label: '31–60 Days Overdue Bucket',
                amount: _formatIndianCurrency(aging.bucket31To60),
                bgColor: const Color(0xFFFFFBEB),
                borderColor: const Color(0xFFFDE68A),
                textColor: const Color(0xFFD97706),
              ),
              const SizedBox(height: 12),

              // Bucket 3: 61–90+ Days (Green card)
              _buildAgingBucketItem(
                label: '61–90+ Days Overdue Bucket',
                amount: _formatIndianCurrency(aging.bucket61Plus),
                bgColor: const Color(0xFFF0FDF4),
                borderColor: const Color(0xFFBBF7D0),
                textColor: const Color(0xFF16A34A),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Supplier Procurement Shares Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Supplier Procurement Shares',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 14),
              if (shares.isEmpty)
                const Text(
                  'No supplier procurement records found for the active scope.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                )
              else
                ...shares.take(6).map((share) {
                  final pctLabel = (share.shareRatio * 100).toStringAsFixed(1);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                share.supplierName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Total bought: ${_formatIndianCurrency(share.totalBought)} ($pctLabel%)',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: share.shareRatio,
                            minHeight: 6,
                            backgroundColor: const Color(0xFFE2E8F0),
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF166534)),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );

    // Right Column: Payment Follow-up & Automated Reminders Log
    final rightCol = Container(
      padding: const EdgeInsets.all(20),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              const Text(
                'Payment Follow-up & Automated Reminders Log',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              ElevatedButton.icon(
                onPressed: sState.isSubmitting || overdueSuppliers.isEmpty
                    ? null
                    : _handleDispatchAllAutoReminders,
                icon: const Icon(LucideIcons.send, size: 13),
                label: const Text(
                  'Auto-Dispatch All Reminders',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (overdueSuppliers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'All suppliers are settled — no outstanding payable balances.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            )
          else
            ...overdueSuppliers.asMap().entries.map((entry) {
              final s = entry.value;
              final balText = _formatIndianCurrency(s.runningPayable);
              return Column(
                children: [
                  _buildFollowUpRow(
                    name: s.name,
                    balance: balText,
                    onWhatsApp: () => _sendInstantWhatsApp(s),
                    onSchedule: () => _showScheduleReminderDialog(s),
                  ),
                  if (entry.key < overdueSuppliers.length - 1)
                    const Divider(height: 24, color: Color(0xFFF1F5F9)),
                ],
              );
            }),

          if (sState.reminderLog.isNotEmpty) ...[
            const Divider(height: 28, color: Color(0xFFE2E8F0)),
            const Text(
              'Dispatched Reminder History',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 10),
            ...sState.reminderLog.take(8).map(
                  (log) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              log.channel,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${log.supplierName} — ${log.message}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            log.status,
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF166534)),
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

    if (isMobile) {
      return Column(
        children: [
          leftCol,
          const SizedBox(height: 18),
          rightCol,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: leftCol),
        const SizedBox(width: 18),
        Expanded(flex: 5, child: rightCol),
      ],
    );
  }

  Widget _buildAgingBucketItem({
    required String label,
    required String amount,
    required Color bgColor,
    required Color borderColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textColor),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amount,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor),
          ),
        ],
      ),
    );
  }

  Widget _buildFollowUpRow({
    required String name,
    required String balance,
    required VoidCallback onWhatsApp,
    required VoidCallback onSchedule,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 450;

        final infoPart = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 3),
            RichText(
              text: TextSpan(
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                children: [
                  const TextSpan(text: 'Balance Due: '),
                  TextSpan(
                    text: balance,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFDC2626)),
                  ),
                ],
              ),
            ),
          ],
        );

        final btnPart = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Send Instant WhatsApp
            InkWell(
              onTap: onWhatsApp,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF86EFAC)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.smartphone, size: 13, color: Color(0xFF16A34A)),
                    SizedBox(width: 5),
                    Text(
                      'Send Instant\nWhatsApp',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF16A34A), height: 1.1),
                    ),
                  ],
                ),
              ),
            ),

            // Dispatch / Schedule Auto-Reminder
            InkWell(
              onTap: onSchedule,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.clock, size: 13, color: Colors.white),
                    SizedBox(width: 5),
                    Text(
                      'Schedule Auto-\nReminder',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white, height: 1.1),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

        if (isNarrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              infoPart,
              const SizedBox(height: 10),
              btnPart,
            ],
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: infoPart),
            const SizedBox(width: 8),
            btnPart,
          ],
        );
      },
    );
  }

  Future<void> _handleAutoTriggerAlert(_SupplierModel supplier) async {
    final rec = SupplierRecord(
      id: supplier.id,
      name: supplier.name,
      phone: supplier.phone,
      email: supplier.email,
      outstandingBalance: supplier.runningPayable,
    );
    try {
      await ref.read(supplierStateProvider.notifier).triggerBalanceAlert(
            supplier: rec,
            channel: 'default',
          );
      if (!mounted) return;
      final payable = supplier.runningPayable.abs().toStringAsFixed(0);
      showDialog(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEFF6FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(LucideIcons.info, size: 22, color: Color(0xFF2563EB)),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '⚡ Automated Balance Alert Triggered!',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Backend processed the balance notice for ${supplier.name} (Payable: ₹$payable).',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3B82F6),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Got it', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, 'Failed to trigger balance alert: $e', type: SnackType.error);
    }
  }

  Future<void> _sendInstantWhatsApp(_SupplierModel supplier) async {
    if (supplier.phone.trim().isEmpty || supplier.phone == '—') {
      AppSnackbar.show(context, 'Supplier phone number is missing.', type: SnackType.error);
      return;
    }
    final rec = SupplierRecord(
      id: supplier.id,
      name: supplier.name,
      phone: supplier.phone,
      email: supplier.email,
      outstandingBalance: supplier.runningPayable,
    );
    try {
      await ref.read(supplierStateProvider.notifier).triggerBalanceAlert(
            supplier: rec,
            channel: 'whatsapp',
          );
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'WhatsApp reminder request confirmed for ${supplier.name}.',
        type: SnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, 'WhatsApp reminder failed: $e', type: SnackType.error);
    }
  }

  Future<void> _handleSendEmailReminder(_SupplierModel supplier) async {
    if (supplier.email.trim().isEmpty || supplier.email == '—' || !supplier.email.contains('@')) {
      AppSnackbar.show(context, 'Valid supplier email is required.', type: SnackType.error);
      return;
    }
    final rec = SupplierRecord(
      id: supplier.id,
      name: supplier.name,
      phone: supplier.phone,
      email: supplier.email,
      outstandingBalance: supplier.runningPayable,
    );
    try {
      await ref.read(supplierStateProvider.notifier).sendEmailReminder(
            supplier: rec,
            payload: {'email': supplier.email},
          );
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Email reminder request submitted for ${supplier.email}.',
        type: SnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, 'Email reminder failed: $e', type: SnackType.error);
    }
  }

  Future<void> _handleDispatchAllAutoReminders() async {
    try {
      await ref.read(supplierStateProvider.notifier).dispatchAutoReminders();
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Automated reminders dispatched via backend.',
        type: SnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, 'Auto-reminders failed: $e', type: SnackType.error);
    }
  }

  Future<void> _handleExportSuppliersCsv() async {
    try {
      var csv = '';
      try {
        csv = await ref.read(supplierStateProvider.notifier).exportSuppliers();
      } catch (_) {
        // Fallback to local suppliers list if backend export endpoint fails
      }

      if (csv.trim().isEmpty && _suppliers.isNotEmpty) {
        final buf = StringBuffer('name,company,phone,email,gstin,address,credit_limit,outstanding_payable\n');
        for (final s in _suppliers) {
          String esc(String v) => '"${v.replaceAll('"', '""')}"';
          buf.writeln(
            '${esc(s.name)},${esc(s.company)},${esc(s.phone)},${esc(s.email)},${esc(s.gstin)},${esc(s.address)},${s.creditLimit.toStringAsFixed(2)},${s.runningPayable.toStringAsFixed(2)}',
          );
        }
        csv = buf.toString();
      }

      if (!mounted) return;
      if (csv.trim().isEmpty) {
        AppSnackbar.show(
          context,
          'No supplier records available to export.',
          type: SnackType.warning,
        );
        return;
      }

      await Clipboard.setData(ClipboardData(text: csv));
      await FileSaver.instance.saveFile(
        name: 'suppliers_export_${DateTime.now().millisecondsSinceEpoch}',
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileExtension: 'csv',
        mimeType: MimeType.csv,
      );

      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Suppliers CSV exported (${csv.trim().split('\n').length} lines) & copied to clipboard.',
        type: SnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, 'Export failed: $e', type: SnackType.error);
    }
  }

  Future<void> _handleExportStatement(_SupplierModel supplier, List<_LedgerEntry> entries) async {
    if (entries.isEmpty) {
      AppSnackbar.show(context, 'No ledger entries to export for ${supplier.name}.', type: SnackType.warning);
      return;
    }
    final buffer = StringBuffer('Date,Description,Debit,Credit,RunningBalance\n');
    for (final e in entries) {
      buffer.writeln(
        '${e.date},"${e.description.replaceAll('"', '""')}",${e.debit ?? 0},${e.credit ?? 0},${e.runningBalance}',
      );
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    AppSnackbar.show(
      context,
      'Statement for ${supplier.name} (${entries.length} entries) copied to clipboard.',
      type: SnackType.success,
    );
  }

  void _showScheduleReminderDialog(_SupplierModel supplier) {
    final balance = _formatIndianCurrency(supplier.runningPayable);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Reminders for ${supplier.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Outstanding balance: $balance', style: const TextStyle(fontSize: 13, color: Color(0xFFDC2626), fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            const Text(
              'Note: POST /suppliers/auto-reminders dispatches reminders immediately. Recurring cron scheduling is not exposed by the documented Supplier API.',
              style: TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.35),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await ref.read(supplierStateProvider.notifier).dispatchAutoReminders(
                  supplier: SupplierRecord(
                    id: supplier.id,
                    name: supplier.name,
                    outstandingBalance: supplier.runningPayable,
                  ),
                );
                if (!mounted) return;
                AppSnackbar.show(context, 'Dispatched reminder via POST /suppliers/auto-reminders.', type: SnackType.success);
              } catch (e) {
                if (!mounted) return;
                AppSnackbar.show(context, 'Reminder dispatch failed: $e', type: SnackType.error);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
            ),
            child: const Text('Dispatch Now'),
          ),
        ],
      ),
    );
  }

  void _showRecordPaymentDialog(_SupplierModel s) {
    final amountCtrl = TextEditingController(
      text: s.runningPayable > 0 && !s.isAdvance ? s.runningPayable.toStringAsFixed(0) : '',
    );
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController(text: 'Supplier settlement');
    String paymentMode = 'Bank Transfer';
    var submitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Record Payment — ${s.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current Payable: ${_formatIndianCurrency(s.runningPayable)}',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount (₹) *'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: paymentMode,
                decoration: const InputDecoration(labelText: 'Payment Mode'),
                items: const ['Bank Transfer', 'UPI', 'Cash', 'Cheque']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => paymentMode = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: refCtrl,
                decoration: const InputDecoration(labelText: 'Reference Number', hintText: 'e.g. NEFT-9988'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: submitting ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                      if (amount <= 0) {
                        AppSnackbar.show(this.context, 'Enter a valid positive payment amount.', type: SnackType.error);
                        return;
                      }
                      setModalState(() => submitting = true);
                      try {
                        await ref.read(supplierStateProvider.notifier).recordSupplierPayment(
                              supplierId: s.id,
                              payload: {
                                'amount': amount,
                                'payment_mode': paymentMode,
                                'reference_number': refCtrl.text.trim(),
                                'notes': notesCtrl.text.trim(),
                              },
                            );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        AppSnackbar.show(this.context, 'Payment recorded for ${s.name}.', type: SnackType.success);
                      } catch (e) {
                        setModalState(() => submitting = false);
                        if (!mounted) return;
                        AppSnackbar.show(this.context, 'Payment failed: $e', type: SnackType.error);
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
              child: Text(submitting ? 'Saving...' : 'Confirm Payment'),
            ),
          ],
        ),
      ),
    );
  }

  void _openSupplierChatDialog(_SupplierModel s) {
    final msgCtrl = TextEditingController();
    ref.read(supplierStateProvider.notifier).fetchSupplierChats(s.id);
    showDialog(
      context: context,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final chatState = ref.watch(supplierStateProvider).chats;
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text('Messages — ${s.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            content: SizedBox(
              width: 380,
              height: 300,
              child: Column(
                children: [
                  Expanded(
                    child: chatState.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : chatState.data.isEmpty
                            ? const Center(
                                child: Text('No messages yet.', style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                              )
                            : ListView.separated(
                                itemCount: chatState.data.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final m = chatState.data[i];
                                  return Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: m.isOwn ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (m.sender.isNotEmpty)
                                          Text(m.sender, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                                        Text(m.message, style: const TextStyle(fontSize: 12.5)),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: msgCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Write a message...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () async {
                          final text = msgCtrl.text.trim();
                          if (text.isEmpty) return;
                          try {
                            await ref.read(supplierStateProvider.notifier).sendSupplierChat(
                                  supplierId: s.id,
                                  message: text,
                                );
                            msgCtrl.clear();
                          } catch (e) {
                            if (!mounted) return;
                            AppSnackbar.show(this.context, 'Failed to send message: $e', type: SnackType.error);
                          }
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
                        child: const Text('Send'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          );
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // REGISTER VENDOR MASTER PROFILE MODAL
  // ═══════════════════════════════════════════════════════════════════════════

  void _showRegisterSupplierDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (ctx) => _RegisterVendorMasterProfileModal(
        onSaved: (newSupplier) {
          AppSnackbar.show(
            context,
            'Supplier ${newSupplier.name} registered successfully!',
            type: SnackType.success,
          );
        },
      ),
    );
  }

  void _showEditSupplierDialog(_SupplierModel s) {
    final nameCtrl = TextEditingController(text: s.name);
    final companyCtrl = TextEditingController(text: s.company);
    final contactCtrl = TextEditingController(text: s.contactPerson);
    final phoneCtrl = TextEditingController(text: s.phone == '—' ? '' : s.phone);
    final emailCtrl = TextEditingController(text: s.email == '—' ? '' : s.email);
    final gstinCtrl = TextEditingController(text: s.gstin == 'Unregistered' ? '' : s.gstin);
    final panCtrl = TextEditingController(text: s.pan == 'N/A' ? '' : s.pan);
    final addressCtrl = TextEditingController(text: s.address);
    final creditLimitCtrl = TextEditingController(text: s.creditLimit.toStringAsFixed(0));
    var paymentTerms = s.paymentTerms.isNotEmpty ? s.paymentTerms : 'Net 30';
    var submitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Edit Supplier: ${s.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Supplier Name *')),
                const SizedBox(height: 8),
                TextField(controller: companyCtrl, decoration: const InputDecoration(labelText: 'Company Name')),
                const SizedBox(height: 8),
                TextField(controller: contactCtrl, decoration: const InputDecoration(labelText: 'Contact Person')),
                const SizedBox(height: 8),
                TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
                const SizedBox(height: 8),
                TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 8),
                TextField(controller: gstinCtrl, decoration: const InputDecoration(labelText: 'GSTIN')),
                const SizedBox(height: 8),
                TextField(controller: panCtrl, decoration: const InputDecoration(labelText: 'PAN')),
                const SizedBox(height: 8),
                TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
                const SizedBox(height: 8),
                TextField(
                  controller: creditLimitCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Credit Limit (₹)'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: ['Immediate', 'Net 15', 'Net 30', 'Net 45', 'Net 60'].contains(paymentTerms)
                      ? paymentTerms
                      : 'Net 30',
                  decoration: const InputDecoration(labelText: 'Credit / Payment Terms'),
                  items: const ['Immediate', 'Net 15', 'Net 30', 'Net 45', 'Net 60']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => paymentTerms = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: submitting ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) {
                        AppSnackbar.show(this.context, 'Supplier Name cannot be empty.', type: SnackType.error);
                        return;
                      }
                      final limit = double.tryParse(creditLimitCtrl.text.trim()) ?? 0.0;
                      if (limit < 0) {
                        AppSnackbar.show(this.context, 'Credit limit cannot be negative.', type: SnackType.error);
                        return;
                      }
                      setModalState(() => submitting = true);
                      try {
                        await ref.read(supplierStateProvider.notifier).updateSupplier(
                              supplierId: s.id,
                              payload: {
                                'name': name,
                                if (companyCtrl.text.trim().isNotEmpty) 'company': companyCtrl.text.trim(),
                                if (contactCtrl.text.trim().isNotEmpty) 'contact_person': contactCtrl.text.trim(),
                                if (phoneCtrl.text.trim().isNotEmpty) 'phone': phoneCtrl.text.trim(),
                                if (emailCtrl.text.trim().isNotEmpty) 'email': emailCtrl.text.trim(),
                                if (gstinCtrl.text.trim().isNotEmpty) 'gstin': gstinCtrl.text.trim().toUpperCase(),
                                if (panCtrl.text.trim().isNotEmpty) 'pan': panCtrl.text.trim().toUpperCase(),
                                if (addressCtrl.text.trim().isNotEmpty) 'address': addressCtrl.text.trim(),
                                'credit_limit': limit,
                                'payment_terms': paymentTerms,
                              },
                            );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        AppSnackbar.show(this.context, 'Supplier $name updated successfully!', type: SnackType.success);
                      } catch (e) {
                        setModalState(() => submitting = false);
                        if (!mounted) return;
                        AppSnackbar.show(this.context, 'Update failed: $e', type: SnackType.error);
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
              child: Text(submitting ? 'Saving...' : 'Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteSupplierDialog(_SupplierModel s) {
    var deleting = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Delete Supplier?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: Text('Are you sure you want to delete "${s.name}"? This action follows backend business rules and cannot be undone.'),
          actions: [
            TextButton(onPressed: deleting ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: deleting
                  ? null
                  : () async {
                      setModalState(() => deleting = true);
                      try {
                        await ref.read(supplierStateProvider.notifier).deleteSupplier(s.id);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        AppSnackbar.show(this.context, 'Supplier "${s.name}" removed successfully.', type: SnackType.success);
                      } catch (e) {
                        setModalState(() => deleting = false);
                        if (!mounted) return;
                        AppSnackbar.show(this.context, 'Delete failed: $e', type: SnackType.error);
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
              child: Text(deleting ? 'Deleting...' : 'Delete'),
            ),
          ],
        ),
      ),
    );
  }

  void _showBulkImportDialog() {
    final csvCtrl = TextEditingController();
    var importing = false;
    String? dialogError;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(LucideIcons.fileSpreadsheet, size: 20, color: Color(0xFF2563EB)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bulk Import Suppliers (CSV)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Upload a .csv file or paste CSV rows with header:\nname,company,phone,email,gstin,address',
                    style: TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: importing
                            ? null
                            : () async {
                                try {
                                  final res = await FilePicker.pickFiles(
                                    type: FileType.custom,
                                    allowedExtensions: const ['csv', 'txt'],
                                    withData: true,
                                  );
                                  if (res == null || res.files.isEmpty) return;
                                  final file = res.files.first;
                                  if (file.bytes != null) {
                                    csvCtrl.text = utf8.decode(
                                      file.bytes!,
                                      allowMalformed: true,
                                    );
                                    setModalState(() => dialogError = null);
                                  }
                                } catch (e) {
                                  setModalState(
                                    () => dialogError = 'Unable to read CSV file: $e',
                                  );
                                }
                              },
                        icon: const Icon(LucideIcons.upload, size: 14),
                        label: const Text('Upload .CSV', style: TextStyle(fontSize: 12)),
                      ),
                      TextButton.icon(
                        onPressed: importing
                            ? null
                            : () {
                                csvCtrl.text =
                                    'name,company,phone,email,gstin,address\nAlpha Traders,Alpha Pvt Ltd,9876543210,alpha@bnxmail.com,27AAAAA0000A1Z5,Mumbai';
                                setModalState(() => dialogError = null);
                              },
                        icon: const Icon(LucideIcons.fileText, size: 14),
                        label: const Text('Insert Sample', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: csvCtrl,
                    maxLines: 5,
                    onChanged: (_) {
                      if (dialogError != null) {
                        setModalState(() => dialogError = null);
                      }
                    },
                    style: const TextStyle(fontSize: 12),
                    decoration: InputDecoration(
                      hintText:
                          'e.g. Alpha Traders,Alpha Pvt Ltd,9876543210,alpha@bnxmail.com,27AAAAA0000A1Z5,Mumbai',
                      hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      dialogError!,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFFDC2626),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: importing ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: importing
                  ? null
                  : () async {
                      final raw = csvCtrl.text.trim();
                      if (raw.isEmpty) {
                        setModalState(() => dialogError = 'Paste or upload CSV data before importing.');
                        return;
                      }
                      final lines = const LineSplitter()
                          .convert(raw)
                          .map((l) => l.trim())
                          .where((l) => l.isNotEmpty)
                          .toList();
                      final rows = <Map<String, dynamic>>[];
                      for (var i = 0; i < lines.length; i++) {
                        final cols = lines[i].split(',').map((c) => c.trim()).toList();
                        if (i == 0 && cols.first.toLowerCase() == 'name') continue;
                        if (cols.isEmpty || cols[0].isEmpty) continue;
                        rows.add({
                          'name': cols[0],
                          if (cols.length > 1 && cols[1].isNotEmpty) 'company': cols[1],
                          if (cols.length > 2 && cols[2].isNotEmpty) 'phone': cols[2],
                          if (cols.length > 3 && cols[3].isNotEmpty) 'email': cols[3],
                          if (cols.length > 4 && cols[4].isNotEmpty) 'gstin': cols[4],
                          if (cols.length > 5 && cols[5].isNotEmpty) 'address': cols[5],
                        });
                      }
                      if (rows.isEmpty) {
                        setModalState(() => dialogError = 'No valid supplier rows detected.');
                        return;
                      }
                      setModalState(() {
                        importing = true;
                        dialogError = null;
                      });
                      try {
                        final res = await ref
                            .read(supplierStateProvider.notifier)
                            .importSuppliers({'suppliers': rows, 'csv': raw});
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        AppSnackbar.show(
                          this.context,
                          'Imported: ${res.importedCount}, Duplicates: ${res.duplicateCount}, Failed: ${res.failedCount}',
                          type: res.failedCount > 0 ? SnackType.warning : SnackType.success,
                        );
                      } catch (e) {
                        setModalState(() {
                          importing = false;
                          dialogError = 'Import failed: $e';
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
              child: Text(importing ? 'Importing...' : 'Import Suppliers'),
            ),
          ],
        ),
      ),
    );
  }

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
}

// ═════════════════════════════════════════════════════════════════════════════
// REGISTER VENDOR MASTER PROFILE MODAL (EXACTLY MATCHING USER SCREENSHOTS 1 & 2)
// ═════════════════════════════════════════════════════════════════════════════

class _RegisterVendorMasterProfileModal extends ConsumerStatefulWidget {
  final void Function(_SupplierModel) onSaved;

  const _RegisterVendorMasterProfileModal({required this.onSaved});

  @override
  ConsumerState<_RegisterVendorMasterProfileModal> createState() =>
      _RegisterVendorMasterProfileModalState();
}

class _RegisterVendorMasterProfileModalState
    extends ConsumerState<_RegisterVendorMasterProfileModal> {
  // Card 1: Basic Information
  final TextEditingController _businessNameCtrl = TextEditingController();
  final TextEditingController _contactPersonCtrl = TextEditingController();
  String _supplierType = 'Local Supplier';
  final TextEditingController _mobileCtrl = TextEditingController();
  final TextEditingController _altPhoneCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _websiteCtrl = TextEditingController();

  // Card 2: Tax & Registration Details
  final TextEditingController _gstinCtrl = TextEditingController();
  final TextEditingController _panCtrl = TextEditingController();
  String _taxRegistration = 'Registered Business';
  String _stateOfSupply = 'Maharashtra';

  // Card 3: Address Details
  final TextEditingController _billingAddressCtrl = TextEditingController();
  final TextEditingController _shippingAddressCtrl = TextEditingController();
  final TextEditingController _cityCtrl = TextEditingController();
  final TextEditingController _pincodeCtrl = TextEditingController();

  // Card 4: Banking & Payment Terms
  final TextEditingController _bankAccountCtrl = TextEditingController();
  final TextEditingController _ifscCtrl = TextEditingController();
  final TextEditingController _upiCtrl = TextEditingController();
  final TextEditingController _openingBalanceCtrl = TextEditingController(text: '0');
  final TextEditingController _creditLimitCtrl = TextEditingController(text: '0');
  String _paymentTerms = 'Net 30';

  String? _formError;
  bool _isSubmitting = false;
  bool _submittedOnce = false;
  final Set<String> _touchedFields = <String>{};

  void _onFieldChanged(String fieldKey) {
    if (!mounted) return;
    setState(() {
      _touchedFields.add(fieldKey);
    });
  }

  String? _fieldError(String fieldKey, String? Function() validator) {
    if (!_submittedOnce && !_touchedFields.contains(fieldKey)) {
      return null;
    }
    return validator();
  }

  @override
  void dispose() {
    _businessNameCtrl.dispose();
    _contactPersonCtrl.dispose();
    _mobileCtrl.dispose();
    _altPhoneCtrl.dispose();
    _emailCtrl.dispose();
    _websiteCtrl.dispose();
    _gstinCtrl.dispose();
    _panCtrl.dispose();
    _billingAddressCtrl.dispose();
    _shippingAddressCtrl.dispose();
    _cityCtrl.dispose();
    _pincodeCtrl.dispose();
    _bankAccountCtrl.dispose();
    _ifscCtrl.dispose();
    _upiCtrl.dispose();
    _openingBalanceCtrl.dispose();
    _creditLimitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 820,
          maxHeight: MediaQuery.of(context).size.height * 0.92,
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
              // 1. TOP HEADER (Screenshots 1 & 2)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: LayoutBuilder(
                  builder: (context, headerConstraints) {
                    final isNarrow = headerConstraints.maxWidth < 450;

                    final iconBox = Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFDCFCE7)),
                      ),
                      child: const Center(
                        child: Icon(LucideIcons.building2, size: 18, color: Color(0xFF16A34A)),
                      ),
                    );

                    final codeBadge = Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Text(
                        'Code: Auto',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                      ),
                    );

                    final closeBtn = InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.x, size: 16, color: Color(0xFF475569)),
                      ),
                    );

                    if (isNarrow) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          iconBox,
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'Register Vendor Profile',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F172A),
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    codeBadge,
                                  ],
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Provide business and contact details.',
                                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          closeBtn,
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        iconBox,
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Register Vendor Master Profile',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                  letterSpacing: -0.3,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Provide your business and contact details to get started.',
                                style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Text(
                            'Code: Auto-Generated',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        closeBtn,
                      ],
                    );
                  },
                ),
              ),

              const Divider(height: 1, color: Color(0xFFF1F5F9)),

              // 2. SCROLLABLE FORM BODY (Screenshots 1 & 2)
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    children: [
                      // CARD 1: Basic Information (Screenshot 1)
                      _buildBasicInformationCard(),

                      const SizedBox(height: 16),

                      // CARD 2: Tax & Registration Details (Screenshot 1)
                      _buildTaxRegistrationCard(),

                      const SizedBox(height: 16),

                      // CARD 3: Address Details (Screenshot 2)
                      _buildAddressDetailsCard(),

                      const SizedBox(height: 16),

                      // CARD 4: Banking & Payment Terms (Screenshot 2)
                      _buildBankingAndPaymentCard(),

                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),

              const Divider(height: 1, color: Color(0xFFF1F5F9)),

              if (_formError != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.circleAlert,
                        size: 16,
                        color: Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _formError!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // 3. BOTTOM ACTIONS (Cancel & Initialize buttons)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: LayoutBuilder(
                  builder: (context, actionConstraints) {
                    final cancelBtn = OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Cancel', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                    );

                    final submitBtn = ElevatedButton.icon(
                      onPressed: _isSubmitting ? null : _saveVendorProfile,
                      icon: const Icon(LucideIcons.check, size: 16, color: Colors.white),
                      label: Text(
                        _isSubmitting ? 'Saving...' : 'Initialize Supplier Master Profile',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669), // Green
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    );

                    if (actionConstraints.maxWidth < 450) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          submitBtn,
                          const SizedBox(height: 8),
                          cancelBtn,
                        ],
                      );
                    }

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        cancelBtn,
                        submitBtn,
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  Future<void> _saveVendorProfile() async {
    if (_isSubmitting) return;
    setState(() {
      _submittedOnce = true;
      _formError = null;
    });

    final mobileErr = _mobileCtrl.text.trim().isEmpty
        ? 'Mobile Number is required (10 digits).'
        : SupplierFormValidators.validatePhone(_mobileCtrl.text);
    final emailErr = _emailCtrl.text.trim().isEmpty
        ? 'Email Address is required.'
        : SupplierFormValidators.validateEmail(_emailCtrl.text);

    final errors = <String?>[
      SupplierFormValidators.validateBusinessName(_businessNameCtrl.text),
      SupplierFormValidators.validateContactPerson(_contactPersonCtrl.text),
      mobileErr,
      SupplierFormValidators.validatePhone(_altPhoneCtrl.text),
      emailErr,
      SupplierFormValidators.validateWebsite(_websiteCtrl.text),
      SupplierFormValidators.validateGstin(
        _gstinCtrl.text,
        taxRegistration: _taxRegistration,
      ),
      SupplierFormValidators.validatePan(_panCtrl.text),
      SupplierFormValidators.validateCity(_cityCtrl.text),
      SupplierFormValidators.validatePincode(_pincodeCtrl.text),
      SupplierFormValidators.validateBankAccount(_bankAccountCtrl.text),
      SupplierFormValidators.validateIfsc(_ifscCtrl.text),
      SupplierFormValidators.validateUpi(_upiCtrl.text),
      SupplierFormValidators.validateOpeningBalance(_openingBalanceCtrl.text),
      SupplierFormValidators.validateCreditLimit(_creditLimitCtrl.text),
    ].whereType<String>().toList();

    if (errors.isNotEmpty) {
      setState(() => _formError = errors.first);
      return;
    }

    final businessName = _businessNameCtrl.text.trim();
    final contactPerson = _contactPersonCtrl.text.trim();
    final phone = _mobileCtrl.text.trim();
    final altPhone = _altPhoneCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final website = _websiteCtrl.text.trim();
    final gstin = _gstinCtrl.text.trim().toUpperCase();
    final pan = _panCtrl.text.trim().toUpperCase();
    final billingAddress = _billingAddressCtrl.text.trim();
    final shippingAddress = _shippingAddressCtrl.text.trim();
    final city = _cityCtrl.text.trim();
    final pincode = _pincodeCtrl.text.trim();
    final bankAccount = _bankAccountCtrl.text.trim();
    final ifsc = _ifscCtrl.text.trim().toUpperCase();
    final upi = _upiCtrl.text.trim();
    final creditLimit = double.parse(_creditLimitCtrl.text.trim());
    final openingBalance = double.parse(_openingBalanceCtrl.text.trim());

    final supplierTypeValue = switch (_supplierType) {
      'Local Supplier' => 'local',
      'Wholesale Vendor' => 'wholesale',
      'Manufacturer' => 'manufacturer',
      'Distributor' => 'distributor',
      _ => _supplierType.toLowerCase(),
    };
    final taxTypeValue = _taxRegistration == 'Unregistered'
        ? 'unregistered'
        : 'registered';

    setState(() => _isSubmitting = true);
    final payload = <String, dynamic>{
      'name': businessName,
      'supplier_name': businessName,
      'company': businessName,
      if (contactPerson.isNotEmpty) 'contact_person': contactPerson,
      'supplier_type': supplierTypeValue,
      if (phone.isNotEmpty) 'phone': phone,
      if (altPhone.isNotEmpty) 'alternate_phone': altPhone,
      if (email.isNotEmpty) 'email': email,
      if (website.isNotEmpty) 'website': website,
      if (gstin.isNotEmpty) 'gstin': gstin,
      if (pan.isNotEmpty) 'pan_number': pan,
      if (billingAddress.isNotEmpty) ...{
        'address': billingAddress,
        'billing_address': billingAddress,
      },
      if (shippingAddress.isNotEmpty) 'shipping_address': shippingAddress,
      if (city.isNotEmpty) 'city': city,
      if (pincode.isNotEmpty) 'pincode': pincode,
      if (bankAccount.isNotEmpty) 'bank_account_number': bankAccount,
      if (ifsc.isNotEmpty) 'ifsc_code': ifsc,
      if (upi.isNotEmpty) 'upi_id': upi,
      'tax_type': taxTypeValue,
      'place_of_supply': _stateOfSupply,
      'state': _stateOfSupply,
      'country': 'India',
      'credit_limit': creditLimit,
      'payment_terms': _paymentTerms,
      'opening_balance': openingBalance,
      'outstanding_balance': 0,
      'total_purchased': 0,
      'status': 'active',
    };

    try {
      final created = await ref.read(supplierStateProvider.notifier).createSupplier(payload);
      if (!mounted) return;
      final mapped = _SupplierModel(
        id: created.id,
        name: created.name,
        company: created.company,
        code: created.displayCode,
        contactPerson: created.contactPerson.isNotEmpty ? created.contactPerson : created.name,
        phone: created.phone,
        email: created.email,
        gstin: created.gstin,
        pan: created.pan,
        creditLimit: created.creditLimit,
        paymentTerms: created.paymentTerms,
        runningPayable: created.outstandingBalance,
        isAdvance: created.hasAdvance,
        status: created.displayStatus,
        statusSubtitle: created.displayStatusSubtitle,
        isRegistered: created.isRegisteredGstin,
      );
      Navigator.pop(context);
      widget.onSaved(mapped);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _formError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // CARD 1: Basic Information
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildBasicInformationCard() {
    return _buildFormCard(
      icon: LucideIcons.user,
      title: 'Basic Information',
      subtitle: 'Enter your business name and contact details.',
      trailing: const Text('* Required fields', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFEF4444))),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 620;

          final f1 = _buildInputField(
            label: 'Supplier / Business Name *',
            controller: _businessNameCtrl,
            hint: 'e.g. TechCorp India Pvt Ltd',
            icon: LucideIcons.building2,
            inputFormatters: SupplierFormValidators.businessNameFormatters,
            errorText: _fieldError('businessName', () => SupplierFormValidators.validateBusinessName(_businessNameCtrl.text)),
            onChanged: (_) => _onFieldChanged('businessName'),
          );
          final f2 = _buildInputField(
            label: 'Contact Person',
            controller: _contactPersonCtrl,
            hint: 'e.g. Harish Menon',
            icon: LucideIcons.user,
            inputFormatters: SupplierFormValidators.contactPersonFormatters,
            errorText: _fieldError('contactPerson', () => SupplierFormValidators.validateContactPerson(_contactPersonCtrl.text)),
            onChanged: (_) => _onFieldChanged('contactPerson'),
          );
          final f3 = _buildDropdownField(
            label: 'Supplier Type',
            value: _supplierType,
            icon: LucideIcons.store,
            items: const ['Local Supplier', 'Wholesale Vendor', 'Manufacturer', 'Distributor'],
            onChanged: (v) => setState(() => _supplierType = v!),
          );

          final f4 = _buildInputField(
            label: 'Mobile Number',
            controller: _mobileCtrl,
            hint: 'e.g. 9876543210',
            icon: LucideIcons.phone,
            keyboardType: TextInputType.phone,
            inputFormatters: SupplierFormValidators.phoneFormatters,
            errorText: _fieldError('mobile', () => SupplierFormValidators.validatePhone(_mobileCtrl.text)),
            onChanged: (_) => _onFieldChanged('mobile'),
          );
          final f5 = _buildInputField(
            label: 'Alternate Phone',
            controller: _altPhoneCtrl,
            hint: 'e.g. 9123456780',
            icon: LucideIcons.phoneCall,
            keyboardType: TextInputType.phone,
            inputFormatters: SupplierFormValidators.phoneFormatters,
            errorText: _fieldError('altPhone', () => SupplierFormValidators.validatePhone(_altPhoneCtrl.text)),
            onChanged: (_) => _onFieldChanged('altPhone'),
          );

          final f6 = _buildInputField(
            label: 'Email Address',
            controller: _emailCtrl,
            hint: 'e.g. supplier@bnxmail.com',
            icon: LucideIcons.mail,
            keyboardType: TextInputType.emailAddress,
            inputFormatters: SupplierFormValidators.emailFormatters,
            errorText: _fieldError('email', () => SupplierFormValidators.validateEmail(_emailCtrl.text)),
            onChanged: (_) => _onFieldChanged('email'),
          );
          final f7 = _buildInputField(
            label: 'Website Link',
            controller: _websiteCtrl,
            hint: 'e.g. www.company.com',
            icon: LucideIcons.link2,
            keyboardType: TextInputType.url,
            inputFormatters: SupplierFormValidators.websiteFormatters,
            errorText: _fieldError('website', () => SupplierFormValidators.validateWebsite(_websiteCtrl.text)),
            onChanged: (_) => _onFieldChanged('website'),
          );

          if (isNarrow) {
            return Column(
              children: [
                f1, const SizedBox(height: 10),
                f2, const SizedBox(height: 10),
                f3, const SizedBox(height: 10),
                f4, const SizedBox(height: 10),
                f5, const SizedBox(height: 10),
                f6, const SizedBox(height: 10),
                f7,
              ],
            );
          }

          return Column(
            children: [
              Row(
                children: [
                  Expanded(flex: 4, child: f1),
                  const SizedBox(width: 10),
                  Expanded(flex: 3, child: f2),
                  const SizedBox(width: 10),
                  Expanded(flex: 3, child: f3),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: f4),
                  const SizedBox(width: 10),
                  Expanded(child: f5),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: f6),
                  const SizedBox(width: 10),
                  Expanded(child: f7),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // CARD 2: Tax & Registration Details
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildTaxRegistrationCard() {
    return _buildFormCard(
      icon: LucideIcons.receipt,
      title: 'Tax & Registration Details',
      subtitle: 'Add your tax and registration information.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 620;

          final f1 = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildInputField(
                label: 'GSTIN ID',
                controller: _gstinCtrl,
                hint: 'e.g. 27AABCU9603R1ZN',
                icon: LucideIcons.creditCard,
                inputFormatters: SupplierFormValidators.gstinFormatters,
                errorText: _fieldError(
                  'gstin',
                  () => SupplierFormValidators.validateGstin(
                    _gstinCtrl.text,
                    taxRegistration: _taxRegistration,
                  ),
                ),
                onChanged: (_) => _onFieldChanged('gstin'),
              ),
            ],
          );
          final f2 = _buildInputField(
            label: 'PAN Number',
            controller: _panCtrl,
            hint: 'e.g. ABCDE1234F',
            icon: LucideIcons.fileText,
            inputFormatters: SupplierFormValidators.panFormatters,
            errorText: _fieldError('pan', () => SupplierFormValidators.validatePan(_panCtrl.text)),
            onChanged: (_) => _onFieldChanged('pan'),
          );
          final f3 = _buildDropdownField(
            label: 'Tax Registration',
            value: _taxRegistration,
            icon: LucideIcons.shieldCheck,
            items: const ['Registered Business', 'Composition Dealer', 'Unregistered'],
            onChanged: (v) => setState(() {
              _taxRegistration = v!;
              if (_gstinCtrl.text.trim().isNotEmpty) {
                _touchedFields.add('gstin');
              }
            }),
          );
          final f4 = _buildDropdownField(
            label: 'State of Supply',
            value: _stateOfSupply,
            icon: LucideIcons.mapPin,
            items: const ['Maharashtra', 'Tamil Nadu', 'Karnataka', 'Delhi', 'Gujarat', 'Telangana', 'Kerala', 'West Bengal'],
            onChanged: (v) => setState(() => _stateOfSupply = v!),
          );

          if (isNarrow) {
            return Column(
              children: [
                f1, const SizedBox(height: 10),
                f2, const SizedBox(height: 10),
                f3, const SizedBox(height: 10),
                f4,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: f1),
              const SizedBox(width: 10),
              Expanded(child: f2),
              const SizedBox(width: 10),
              Expanded(child: f3),
              const SizedBox(width: 10),
              Expanded(child: f4),
            ],
          );
        },
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // CARD 3: Address Details (Screenshot 2)
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildAddressDetailsCard() {
    return _buildFormCard(
      icon: LucideIcons.mapPin,
      title: 'Address Details',
      subtitle: 'Provide your business and warehouse addresses.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 620;

          final f1 = _buildInputField(
            label: 'Billing Headquarters Address',
            controller: _billingAddressCtrl,
            hint: 'e.g. No: 3663, TNHB Color',
            icon: LucideIcons.building,
            inputFormatters: SupplierFormValidators.addressFormatters,
            onChanged: (_) => _onFieldChanged('billingAddress'),
          );
          final f2 = _buildInputField(
            label: 'Shipping Warehouse Address',
            controller: _shippingAddressCtrl,
            hint: 'e.g. TNHB Industrial Area',
            icon: LucideIcons.warehouse,
            inputFormatters: SupplierFormValidators.addressFormatters,
            onChanged: (_) => _onFieldChanged('shippingAddress'),
          );
          final f3 = _buildInputField(
            label: 'City',
            controller: _cityCtrl,
            hint: 'e.g. Chennai',
            icon: LucideIcons.building,
            inputFormatters: SupplierFormValidators.cityFormatters,
            errorText: _fieldError('city', () => SupplierFormValidators.validateCity(_cityCtrl.text)),
            onChanged: (_) => _onFieldChanged('city'),
          );
          final f4 = _buildInputField(
            label: 'Postal Code (Pincode)',
            controller: _pincodeCtrl,
            hint: 'e.g. 602001',
            icon: LucideIcons.mail,
            keyboardType: TextInputType.number,
            inputFormatters: SupplierFormValidators.pincodeFormatters,
            errorText: _fieldError('pincode', () => SupplierFormValidators.validatePincode(_pincodeCtrl.text)),
            onChanged: (_) => _onFieldChanged('pincode'),
          );

          if (isNarrow) {
            return Column(
              children: [
                f1, const SizedBox(height: 10),
                f2, const SizedBox(height: 10),
                f3, const SizedBox(height: 10),
                f4,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: f1),
              const SizedBox(width: 10),
              Expanded(child: f2),
              const SizedBox(width: 10),
              Expanded(child: f3),
              const SizedBox(width: 10),
              Expanded(child: f4),
            ],
          );
        },
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // CARD 4: Banking & Payment Terms (Screenshot 2)
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildBankingAndPaymentCard() {
    return _buildFormCard(
      icon: LucideIcons.creditCard,
      title: 'Banking & Payment Terms',
      subtitle: 'Add your bank details and payment preferences.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Bank Account, IFSC, UPI ID
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 620;

              final f1 = _buildInputField(
                label: 'Bank Account Number',
                controller: _bankAccountCtrl,
                hint: 'e.g. 912345678901',
                icon: LucideIcons.creditCard,
                keyboardType: TextInputType.number,
                inputFormatters: SupplierFormValidators.bankAccountFormatters,
                errorText: _fieldError('bankAccount', () => SupplierFormValidators.validateBankAccount(_bankAccountCtrl.text)),
                onChanged: (_) => _onFieldChanged('bankAccount'),
              );
              final f2 = _buildInputField(
                label: 'IFSC Code',
                controller: _ifscCtrl,
                hint: 'e.g. SBIN0001234',
                icon: LucideIcons.landmark,
                inputFormatters: SupplierFormValidators.ifscFormatters,
                errorText: _fieldError('ifsc', () => SupplierFormValidators.validateIfsc(_ifscCtrl.text)),
                onChanged: (_) => _onFieldChanged('ifsc'),
              );
              final f3 = _buildInputField(
                label: 'UPI ID',
                controller: _upiCtrl,
                hint: 'e.g. vendor@upi',
                icon: LucideIcons.smartphone,
                inputFormatters: SupplierFormValidators.upiFormatters,
                errorText: _fieldError('upi', () => SupplierFormValidators.validateUpi(_upiCtrl.text)),
                onChanged: (_) => _onFieldChanged('upi'),
              );

              if (isNarrow) {
                return Column(
                  children: [
                    f1, const SizedBox(height: 10),
                    f2, const SizedBox(height: 10),
                    f3,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: f1),
                  const SizedBox(width: 10),
                  Expanded(child: f2),
                  const SizedBox(width: 10),
                  Expanded(child: f3),
                ],
              );
            },
          ),

          const SizedBox(height: 14),

          // Sub-Card: Credit & Payment Details (Screenshot 2)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFDCFCE7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(LucideIcons.clock, size: 14, color: Color(0xFF166534)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Credit & Payment Details',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 620;

                    final f1 = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildInputField(
                          label: 'Opening Payable Balance (₹)',
                          controller: _openingBalanceCtrl,
                          hint: '0',
                          prefixText: '₹ ',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          inputFormatters: SupplierFormValidators.openingBalanceFormatters,
                          errorText: _fieldError('openingBalance', () => SupplierFormValidators.validateOpeningBalance(_openingBalanceCtrl.text)),
                          onChanged: (_) => _onFieldChanged('openingBalance'),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Keep positive if you owe them, negative for advance payment',
                          style: TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                        ),
                      ],
                    );

                    final f2 = _buildInputField(
                      label: 'Credit Limit Allowance (₹)',
                      controller: _creditLimitCtrl,
                      hint: '200000',
                      prefixText: '₹ ',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: SupplierFormValidators.creditLimitFormatters,
                      errorText: _fieldError('creditLimit', () => SupplierFormValidators.validateCreditLimit(_creditLimitCtrl.text)),
                      onChanged: (_) => _onFieldChanged('creditLimit'),
                    );

                    final f3 = _buildDropdownField(
                      label: 'Payment Terms (Days)',
                      value: _paymentTerms,
                      icon: LucideIcons.calendar,
                      items: const ['Immediate', 'Net 15', 'Net 30', 'Net 45', 'Net 60'],
                      onChanged: (v) => setState(() => _paymentTerms = v!),
                    );

                    if (isNarrow) {
                      return Column(
                        children: [
                          f1, const SizedBox(height: 10),
                          f2, const SizedBox(height: 10),
                          f3,
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: f1),
                        const SizedBox(width: 10),
                        Expanded(child: f2),
                        const SizedBox(width: 10),
                        Expanded(child: f3),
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

  // ───────────────────────────────────────────────────────────────────────────
  // CARD & FIELD HELPERS
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildFormCard({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAFDFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCFCE7), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Strip
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Icon(icon, size: 14, color: const Color(0xFF166534)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              subtitle,
                              style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing,
                ],
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFFDCFCE7)),

          // Body
          Padding(
            padding: const EdgeInsets.all(14),
            child: child,
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required String hint,
    IconData? icon,
    String? prefixText,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    final hasError = errorText != null && errorText.isNotEmpty;
    final borderColor = hasError ? const Color(0xFFDC2626) : const Color(0xFFE2E8F0);
    final focusedBorderColor = hasError ? const Color(0xFFDC2626) : const Color(0xFF16A34A);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: hasError ? const Color(0xFFDC2626) : const Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 38,
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            onChanged: onChanged,
            style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
              prefixIcon: icon != null
                  ? Icon(icon, size: 14, color: hasError ? const Color(0xFFDC2626) : const Color(0xFF94A3B8))
                  : (prefixText != null
                      ? Padding(
                          padding: const EdgeInsets.only(left: 10, top: 9),
                          child: Text(prefixText, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                        )
                      : null),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              filled: true,
              fillColor: hasError ? const Color(0xFFFEF2F2) : Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: focusedBorderColor, width: 1.2)),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(LucideIcons.circleAlert, size: 11, color: Color(0xFFDC2626)),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  errorText,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String value,
    required IconData icon,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
        ),
        const SizedBox(height: 5),
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: items.contains(value) ? value : items.first,
              isExpanded: true,
              icon: const Icon(LucideIcons.chevronDown, size: 13, color: Color(0xFF64748B)),
              items: items.map((it) {
                return DropdownMenuItem(
                  value: it,
                  child: Row(
                    children: [
                      Icon(icon, size: 14, color: const Color(0xFF94A3B8)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(it, style: const TextStyle(fontSize: 11.5, color: Color(0xFF0F172A)), overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: onChanged,
            ),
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


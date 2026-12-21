import '../../subscription/models/subscription_limits.dart';
import '../../subscription/providers/subscription_provider.dart';
import '../../subscription/widgets/subscription_access_ui.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/navigation/navigation_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_kpi_card.dart';
import '../../../core/widgets/safe_currency_text.dart';
import '../../../widgets/app_ui_kit.dart';
import '../../../widgets/bento/bento.dart';
import '../accounting/models/accounting_models.dart';
import '../providers/accounting_provider.dart';

// ══════════════════════════════════════════════════════════════════════════════
// DATA MODELS FOR BENTO ACCOUNTING DASHBOARD
// ══════════════════════════════════════════════════════════════════════════════

class _BankAccountData {
  final String id;
  String name;
  String holder;
  double balance;
  double income;
  double expenses;
  String lastTxn;
  bool isHighlighted;
  String? accountNumber;
  String? ifsc;
  String? branch;
  String? accountType;
  String? status;

  _BankAccountData({
    required this.id,
    required this.name,
    required this.holder,
    required this.balance,
    this.income = 0,
    this.expenses = 0,
    this.lastTxn = 'No transactions yet',
    this.isHighlighted = false,
    this.accountNumber,
    this.ifsc,
    this.branch,
    this.accountType,
    this.status,
  });
}

class _DayBookItem {
  final String id;
  final String date;
  final String category;
  final String mode;
  final String type; // 'EXPENSE' or 'INCOME'
  final double amount;
  final bool isSpecialHighlight = false;

  _DayBookItem({
    required this.id,
    required this.date,
    required this.category,
    required this.mode,
    required this.type,
    required this.amount,
  });
}

// ══════════════════════════════════════════════════════════════════════════════
// ACCOUNTING PAGE WIDGET
// ══════════════════════════════════════════════════════════════════════════════

class AccountingPage extends ConsumerStatefulWidget {
  const AccountingPage({super.key});

  @override
  ConsumerState<AccountingPage> createState() => _AccountingPageState();
}

class _AccountingPageState extends ConsumerState<AccountingPage> {
  // Active Tab Index (defaults to 0: P & L to match Image 1 & 2)
  int _activeTab = 0;

  final List<String> _tabLabels = [
    'P & L',
    'Balance Sheet',
    'Receivables & Payables',
    'Expenses',
    'Cash & Bank',
    'GST',
    'Day Book',
  ];

  // Bank accounts mapped reactively from accountingStateProvider
  List<_BankAccountData> get _bankAccounts {
    final accounts = ref.read(accountingStateProvider).bankAccounts.data;
    return [
      for (int i = 0; i < accounts.length; i++)
        _BankAccountData(
          id: accounts[i].id,
          name: accounts[i].bankName,
          holder: accounts[i].accountHolder,
          balance: accounts[i].currentBalance,
          income: accounts[i].totalIncome,
          expenses: accounts[i].totalExpenses,
          lastTxn: accounts[i].lastTransactionDate.isNotEmpty
              ? accounts[i].lastTransactionDate
              : 'No transactions yet',
          isHighlighted: i == 0,
          accountNumber: accounts[i].maskedAccountNumber,
          ifsc: accounts[i].ifsc,
          branch: accounts[i].branch,
          accountType: accounts[i].accountType,
          status: accounts[i].status,
        ),
    ];
  }

  // Day Book dataset mapped reactively from accountingStateProvider
  List<_DayBookItem> get _dayBookRecords {
    final entries = ref.read(accountingStateProvider).ledgerEntries.data;
    final list = entries
        .map(
          (e) => _DayBookItem(
            id: e.id,
            date: e.date,
            category: e.category,
            mode: e.mode,
            type: e.isIncome ? 'INCOME' : 'EXPENSE',
            amount: e.amount,
          ),
        )
        .toList();
    list.sort((a, b) {
      int cmp = 0;
      switch (_sortColumn) {
        case 'date':
          cmp = a.date.compareTo(b.date);
          break;
        case 'category':
          cmp = a.category.compareTo(b.category);
          break;
        case 'mode':
          cmp = a.mode.compareTo(b.mode);
          break;
        case 'type':
          cmp = a.type.compareTo(b.type);
          break;
        case 'amount':
          cmp = a.amount.compareTo(b.amount);
          break;
      }
      return _sortAscending ? cmp : -cmp;
    });
    return list;
  }

  // Sorting state for Day Book table
  String _sortColumn = 'date';
  bool _sortAscending = false;

  // Receivables & Payables state
  final ScrollController _mobileTabScrollController = ScrollController();
  final TextEditingController _rpSearchController = TextEditingController();
  final TextEditingController _rpMinController = TextEditingController();
  final TextEditingController _rpMaxController = TextEditingController();
  String _rpSelectedStatus = 'All Statuses';
  DateTime? _rpFromDate;
  DateTime? _rpToDate;
  int _rpCurrentPage = 0;
  static const int _rpPageSize = 6;
  int _dayBookCurrentPage = 0;
  static const int _dayBookPageSize = 10;
  bool _showAllPartyView = false;
  String? _selectedCustomerProfileName;
  bool get _isLoadingReceivables {
    final s = ref.read(accountingStateProvider);
    return s.receivables.isLoading || s.payables.isLoading;
  }

  DateTime get _rpLastUpdated =>
      ref.read(accountingStateProvider).receivables.lastFetchedAt ??
      DateTime.now();

  List<Map<String, dynamic>> get _invoicesList {
    final invoices = ref.read(accountingStateProvider).receivables.data;
    return invoices.map((inv) {
      return <String, dynamic>{
        'id': inv.id,
        'partyName': inv.customerName,
        'clientEmail': '',
        'invNumber': inv.invoiceNumber,
        'dueDate': inv.dueDate,
        'totalAmount': inv.totalAmount,
        'paidAmount': inv.paidAmount,
        'pendingAmount': inv.pendingAmount,
        'status': inv.status,
      };
    }).toList();
  }

  int? _cashBankShowLimit = 3; // 3, 6, or null (All)

  Future<void> _fetchReceivablesData() async {
    await ref
        .read(accountingStateProvider.notifier)
        .loadTabIfNeeded(2, force: true);
  }

  DateTime? _parseInvoiceDueDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed != null) return parsed;
    final parts = raw.trim().split(RegExp(r'[-/]'));
    if (parts.length == 3) {
      final a = int.tryParse(parts[0]);
      final b = int.tryParse(parts[1]);
      final c = int.tryParse(parts[2]);
      if (a != null && b != null && c != null) {
        if (a > 100) return DateTime(a, b, c);
        if (c > 100) return DateTime(c, b, a);
      }
    }
    return null;
  }

  double get _totalReceivables {
    return _invoicesList.fold<double>(
      0.0,
      (sum, inv) => sum + ((inv['pendingAmount'] as num?)?.toDouble() ?? 0.0),
    );
  }

  int get _pendingInvoicesCount => _invoicesList
      .where((inv) => ((inv['pendingAmount'] as num?)?.toDouble() ?? 0.0) > 0)
      .length;

  List<Map<String, dynamic>> get _overdueOnlyList {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return _invoicesList.where((inv) {
      final pending = (inv['pendingAmount'] as num?)?.toDouble() ?? 0.0;
      if (pending <= 0) return false;
      final status = (inv['status'] ?? '').toString().toLowerCase();
      final dt = _parseInvoiceDueDate(inv['dueDate']?.toString());
      if (dt != null) {
        final d = DateTime(dt.year, dt.month, dt.day);
        return d.isBefore(today) || status == 'overdue';
      }
      return status == 'overdue';
    }).toList();
  }

  int get _overdueInvoicesCount => _overdueOnlyList.length;

  double get _overdueAmount => _overdueOnlyList.fold<double>(
    0.0,
    (sum, inv) => sum + ((inv['pendingAmount'] as num?)?.toDouble() ?? 0.0),
  );

  List<Map<String, dynamic>> get _filteredInvoices {
    return _invoicesList.where((inv) {
      if (_rpSearchController.text.isNotEmpty) {
        final query = _rpSearchController.text.toLowerCase().trim();
        final party = (inv['partyName'] ?? '').toString().toLowerCase();
        final numStr = (inv['invNumber'] ?? '').toString().toLowerCase();
        if (!party.contains(query) && !numStr.contains(query)) {
          return false;
        }
      }
      if (_rpSelectedStatus != 'All Statuses') {
        final st = (inv['status'] ?? '').toString().toLowerCase();
        if (st != _rpSelectedStatus.toLowerCase()) return false;
      }
      if (_rpFromDate != null && _rpToDate != null) {
        final dt = _parseInvoiceDueDate(inv['dueDate']?.toString());
        if (dt != null) {
          final start = DateTime(
            _rpFromDate!.year,
            _rpFromDate!.month,
            _rpFromDate!.day,
          );
          final end = DateTime(
            _rpToDate!.year,
            _rpToDate!.month,
            _rpToDate!.day,
            23,
            59,
            59,
          );
          if (dt.isBefore(start) || dt.isAfter(end)) return false;
        }
      }
      if (_rpMinController.text.isNotEmpty) {
        final minVal = double.tryParse(_rpMinController.text.trim());
        if (minVal != null &&
            ((inv['pendingAmount'] as num?)?.toDouble() ?? 0.0) < minVal) {
          return false;
        }
      }
      if (_rpMaxController.text.isNotEmpty) {
        final maxVal = double.tryParse(_rpMaxController.text.trim());
        if (maxVal != null &&
            ((inv['pendingAmount'] as num?)?.toDouble() ?? 0.0) > maxVal) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  List<Map<String, dynamic>> get _pagedInvoices {
    final all = _filteredInvoices;
    if (all.isEmpty) return const [];
    final maxPage = (all.length - 1) ~/ _rpPageSize;
    final page = _rpCurrentPage.clamp(0, maxPage);
    final start = page * _rpPageSize;
    final end = math.min(start + _rpPageSize, all.length);
    return all.sublist(start, end);
  }

  List<_DayBookItem> get _pagedDayBookRecords {
    final all = _dayBookRecords;
    if (all.isEmpty) return const [];
    final maxPage = (all.length - 1) ~/ _dayBookPageSize;
    final page = _dayBookCurrentPage.clamp(0, maxPage);
    final start = page * _dayBookPageSize;
    final end = math.min(start + _dayBookPageSize, all.length);
    return all.sublist(start, end);
  }

  Widget _buildPaginationFooter({
    required int totalItems,
    required int currentPage,
    required int pageSize,
    required String itemLabel,
    required ValueChanged<int> onPageChanged,
  }) {
    if (totalItems <= 0) return const SizedBox.shrink();
    final maxPage = (totalItems - 1) ~/ pageSize;
    final safePage = currentPage.clamp(0, maxPage);
    final start = (safePage * pageSize) + 1;
    final end = math.min((safePage + 1) * pageSize, totalItems);
    final canPrev = safePage > 0;
    final canNext = safePage < maxPage;

    Widget navBtn({
      required IconData icon,
      required bool enabled,
      required VoidCallback onTap,
      required String tooltip,
    }) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: enabled ? Colors.white : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: enabled
                    ? const Color(0xFFCBD5E1)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Icon(
              icon,
              size: 14,
              color: enabled
                  ? const Color(0xFF334155)
                  : const Color(0xFFCBD5E1),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14, left: 4, right: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              'Showing $start - $end of $totalItems $itemLabel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              navBtn(
                icon: LucideIcons.chevronLeft,
                enabled: canPrev,
                tooltip: 'Previous page',
                onTap: () => onPageChanged(safePage - 1),
              ),
              const SizedBox(width: 8),
              navBtn(
                icon: LucideIcons.chevronRight,
                enabled: canNext,
                tooltip: 'Next page',
                onTap: () => onPageChanged(safePage + 1),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _rpSearchController.addListener(() => setState(() => _rpCurrentPage = 0));
    _rpMinController.addListener(() => setState(() => _rpCurrentPage = 0));
    _rpMaxController.addListener(() => setState(() => _rpCurrentPage = 0));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(accountingStateProvider.notifier)
          .initializeIfNeeded(activeTabIndex: _activeTab);
    });
  }

  @override
  void dispose() {
    _mobileTabScrollController.dispose();
    _rpSearchController.dispose();
    _rpMinController.dispose();
    _rpMaxController.dispose();
    super.dispose();
  }

  // ══════════════════════════════════════════════════════════════════════════
  // CALCULATED METRICS (API-DRIVEN FROM ACCOUNTING STATE PROVIDER)
  // ══════════════════════════════════════════════════════════════════════════
  double get _grossRevenue {
    final s = ref.read(accountingStateProvider);
    final pl = s.profitLoss.data;
    if (pl.totalIncome > 0) return pl.totalIncome;
    final breakdownSum = _derivedRevenueBreakdown.fold<double>(
      0.0,
      (sum, item) => sum + item.amount,
    );
    if (breakdownSum > 0) return breakdownSum;
    if (pl.netProfit != 0) return pl.netProfit + pl.totalExpenses;
    return 0.0;
  }

  double get _totalExpenses =>
      ref.read(accountingStateProvider).profitLoss.data.totalExpenses;

  double get _netProfit {
    final pl = ref.read(accountingStateProvider).profitLoss.data;
    if (pl.netProfit != 0 || (pl.totalIncome == 0 && pl.totalExpenses == 0)) {
      return pl.netProfit;
    }
    return _grossRevenue - _totalExpenses;
  }

  double get _gstPayable {
    final s = ref.read(accountingStateProvider);
    if (s.balanceSheet.data.gstPayable != 0) {
      return s.balanceSheet.data.gstPayable;
    }
    return s.gstReconciliations.data.fold(0.0, (sum, g) => sum + g.gstPayable);
  }

  double get _totalCashBalance =>
      ref.read(accountingStateProvider).balanceSheet.data.cashInHand;

  double get _totalBankBalance {
    return _bankAccounts.fold(0.0, (sum, b) => sum + b.balance);
  }

  double get _totalAvailableFunds {
    return _totalCashBalance + _totalBankBalance;
  }

  double get _combinedBalance => _totalAvailableFunds;

  // ══════════════════════════════════════════════════════════════════════════
  // MODERNIZED MACOS DESKTOP ACCOUNTING DASHBOARD UI
  // ══════════════════════════════════════════════════════════════════════════

  Widget _buildMacOsLayout(BuildContext context, double screenWidth) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final double horizontalPadding = availableWidth >= 1300
            ? 32.0
            : (availableWidth >= 800 ? 24.0 : 16.0);
        final double verticalPadding = availableWidth >= 1300 ? 28.0 : 20.0;

        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FB),
          body: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                verticalPadding,
                horizontalPadding,
                44,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMacOsPageHeader(context),
                  const SizedBox(height: 22),
                  _buildMacOsTopMetrics(availableWidth),
                  const SizedBox(height: 24),
                  _buildMacOsTabNavigation(),
                  const SizedBox(height: 20),
                  _buildMacOsActiveTabContent(availableWidth),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMacOsPageHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48), // Rose/Magenta
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x28E11D48),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  LucideIcons.fileText,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text(
                      'Accounting',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.6,
                        height: 1.2,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Compliance-ready financial management and GST reporting.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF64748B),
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        ElevatedButton.icon(
          onPressed: () => _openRecordEntryModal(context),
          icon: const Icon(LucideIcons.plus, size: 16),
          label: const Text(
            'Record Entry',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              letterSpacing: -0.2,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
            shadowColor: const Color(0x332563EB),
          ),
        ),
      ],
    );
  }

  Widget _buildMacOsTopMetrics(double screenWidth) {
    final card1 = _buildMacOsKpiCard(
      label: 'GROSS REVENUE',
      formattedValue: '₹${_formatNumber(_grossRevenue)}',
      accentColor: const Color(0xFF8B5CF6), // Purple
      iconBgColor: const Color(0xFFF3E8FF),
      iconWidget: const Icon(
        LucideIcons.trendingUp,
        color: Color(0xFF8B5CF6),
        size: 17,
      ),
    );

    final card2 = _buildMacOsKpiCard(
      label: 'TOTAL EXPENSES',
      formattedValue: '₹${_formatNumber(_totalExpenses)}',
      accentColor: const Color(0xFFEF4444), // Red
      iconBgColor: const Color(0xFFFEE2E2),
      iconWidget: const Icon(
        LucideIcons.trendingDown,
        color: Color(0xFFEF4444),
        size: 17,
      ),
    );

    final card3 = _buildMacOsKpiCard(
      label: 'NET PROFIT',
      formattedValue: '₹${_formatNumber(_netProfit)}',
      accentColor: const Color(0xFF0EA5E9), // Cyan / Sky
      iconBgColor: const Color(0xFFE0F2FE),
      iconWidget: const Text(
        '₹',
        style: TextStyle(
          color: Color(0xFF0284C7),
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    final card4 = _buildMacOsKpiCard(
      label: 'GST PAYABLE',
      formattedValue: '₹${_formatNumber(_gstPayable)}',
      accentColor: const Color(0xFF10B981), // Mint / Green
      iconBgColor: const Color(0xFFDCFCE7),
      iconWidget: const Icon(
        LucideIcons.shieldCheck,
        color: Color(0xFF10B981),
        size: 17,
      ),
      onTap: () => ref.read(navigationProvider.notifier).setRoute(AppRoute.gst),
    );

    if (screenWidth >= 1050) {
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
    }

    if (screenWidth >= 520) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: card1),
              const SizedBox(width: 14),
              Expanded(child: card2),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: card3),
              const SizedBox(width: 14),
              Expanded(child: card4),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        card1,
        const SizedBox(height: 12),
        card2,
        const SizedBox(height: 12),
        card3,
        const SizedBox(height: 12),
        card4,
      ],
    );
  }

  Widget _buildMacOsKpiCard({
    required String label,
    required String formattedValue,
    required Color accentColor,
    required Color iconBgColor,
    required Widget iconWidget,
    VoidCallback? onTap,
  }) {
    return AppKpiCard(
      label: label,
      value: formattedValue,
      accentColor: accentColor,
      iconBgColor: iconBgColor,
      icon: iconWidget,
      statusText: 'LIVE POSITION',
      onTap: onTap,
    );
  }

  Widget _buildMacOsTabNavigation() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x04000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(_tabLabels.length, (index) {
            final isSelected = _activeTab == index;

            Color selectedBg;
            if (index == 0) {
              selectedBg = const Color(0xFF4F46E5); // Indigo for P & L
            } else if (index == 1) {
              selectedBg = const Color(0xFF2563EB); // Blue for Balance Sheet
            } else if (index == 2) {
              selectedBg = const Color(
                0xFF7C3AED,
              ); // Purple for Receivables & Payables
            } else if (index == 3) {
              selectedBg = const Color(0xFFEF4444); // Red for Expenses
            } else if (index == 4) {
              selectedBg = const Color(0xFFF59E0B); // Amber for Cash & Bank
            } else if (index == 5) {
              selectedBg = const Color(0xFF059669); // Emerald for GST
            } else if (index == 6) {
              selectedBg = const Color(0xFF3B5998); // Slate for Day Book
            } else {
              selectedBg = const Color(0xFF166534);
            }

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: InkWell(
                onTap: () => _selectTab(index),
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8.5,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? selectedBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: selectedBg.withValues(alpha: 0.28),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      _tabLabels[index],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : const Color(0xFF475569),
                        letterSpacing: -0.1,
                      ),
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

  Widget _buildMacOsActiveTabContent(double screenWidth) {
    switch (_activeTab) {
      case 0:
        if (screenWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: _buildMacOsRevenueBreakdown()),
              const SizedBox(width: 20),
              Expanded(flex: 6, child: _buildMacOsExpenseBreakdown()),
            ],
          );
        }
        return Column(
          children: [
            _buildMacOsRevenueBreakdown(),
            const SizedBox(height: 20),
            _buildMacOsExpenseBreakdown(),
          ],
        );
      case 1:
        return _buildBalanceSheetTab(false, screenWidth);
      case 2:
        return _buildReceivablesPayablesTab(false, screenWidth);
      case 3:
        return _buildExpensesTab(false);
      case 4:
        return _buildCashBankTab(false, screenWidth);
      case 5:
        return _buildGSTTab(false, screenWidth);
      case 6:
        return _buildDayBookTab(false, screenWidth);
      default:
        if (screenWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: _buildMacOsRevenueBreakdown()),
              const SizedBox(width: 20),
              Expanded(flex: 6, child: _buildMacOsExpenseBreakdown()),
            ],
          );
        }
        return Column(
          children: [
            _buildMacOsRevenueBreakdown(),
            const SizedBox(height: 20),
            _buildMacOsExpenseBreakdown(),
          ],
        );
    }
  }

  List<ProfitLossCategoryItem> get _derivedRevenueBreakdown {
    const standardCategories = <String>[
      'Sales Revenue',
      'Service Income',
      'Other Income',
    ];
    final s = ref.read(accountingStateProvider);
    final pl = s.profitLoss.data;
    final Map<String, double> totals = {
      for (final c in standardCategories) c: 0.0,
    };

    if (pl.revenueBreakdown.isNotEmpty) {
      for (final item in pl.revenueBreakdown) {
        final key = item.category.trim().isEmpty
            ? 'Other Income'
            : item.category.trim();
        totals[key] = (totals[key] ?? 0.0) + item.amount;
      }
    } else {
      final ledgerIncome = s.ledgerEntries.data
          .where((x) => x.isIncome)
          .toList();
      if (ledgerIncome.isNotEmpty) {
        for (final e in ledgerIncome) {
          final key = e.category.trim().isEmpty
              ? 'Sales Revenue'
              : e.category.trim();
          totals[key] = (totals[key] ?? 0.0) + e.amount;
        }
      } else if (pl.totalIncome > 0) {
        totals['Sales Revenue'] = pl.totalIncome;
      }
    }

    return totals.entries
        .map((e) => ProfitLossCategoryItem(category: e.key, amount: e.value))
        .toList();
  }

  List<ProfitLossCategoryItem> get _derivedExpenseBreakdown {
    const standardCategories = <String>[
      'Office Expenses',
      'Rent & Utilities',
      'Salary & Wages',
      'Marketing & Advertising',
      'Travel & Meals',
      'Vehicle Expenses',
      'Software & Subscription',
      'Repairs & Maintenance',
      'Bank Charges',
      'Taxes & Government Fees',
      'Insurance',
      'Inventory Purchase',
      'Miscellaneous',
    ];
    final s = ref.read(accountingStateProvider);
    final pl = s.profitLoss.data;
    final Map<String, double> totals = {
      for (final c in standardCategories) c: 0.0,
    };

    if (pl.expenseBreakdown.isNotEmpty) {
      for (final item in pl.expenseBreakdown) {
        final key = item.category.trim().isEmpty
            ? 'Miscellaneous'
            : item.category.trim();
        totals[key] = (totals[key] ?? 0.0) + item.amount;
      }
    } else {
      final ledgerExp = s.ledgerEntries.data.where((x) => !x.isIncome).toList();
      if (ledgerExp.isNotEmpty) {
        for (final e in ledgerExp) {
          final key = e.category.trim().isEmpty
              ? 'Miscellaneous'
              : e.category.trim();
          totals[key] = (totals[key] ?? 0.0) + e.amount;
        }
      } else if (s.expenses.data.isNotEmpty) {
        for (final ex in s.expenses.data) {
          final key = ex.category.trim().isEmpty
              ? 'Miscellaneous'
              : ex.category.trim();
          totals[key] = (totals[key] ?? 0.0) + ex.amount;
        }
      } else if (pl.totalExpenses > 0) {
        totals['Miscellaneous'] = pl.totalExpenses;
      }
    }

    return totals.entries
        .map((e) => ProfitLossCategoryItem(category: e.key, amount: e.value))
        .toList();
  }

  Widget _buildAccountingInlineState({
    required bool isLoading,
    required String? error,
    required VoidCallback onRetry,
    String emptyMessage = 'No records available yet.',
  }) {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
        ),
      );
    }
    if (error != null && error.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Row(
          children: [
            const Icon(
              LucideIcons.alertCircle,
              color: Color(0xFFDC2626),
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                error,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF991B1B),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: Text(
          emptyMessage,
          style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
        ),
      ),
    );
  }

  Widget _buildMacOsRevenueBreakdown() {
    final plState = ref.read(accountingStateProvider).profitLoss;
    final items = _derivedRevenueBreakdown;
    final total = plState.data.totalIncome > 0
        ? plState.data.totalIncome
        : items.fold<double>(0.0, (s, e) => s + e.amount);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x05000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.arrowUpRight,
                        color: Color(0xFF10B981),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Flexible(
                      child: Text(
                        'Revenue Breakdown',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${items.length} ${items.length == 1 ? 'Source' : 'Sources'}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 16),
          if (items.isEmpty)
            _buildAccountingInlineState(
              isLoading: plState.isLoading,
              error: plState.hasError ? plState.error : null,
              emptyMessage: 'No revenue records for this period.',
              onRetry: () => ref
                  .read(accountingStateProvider.notifier)
                  .loadTabIfNeeded(0, force: true),
            )
          else
            ...items.map((item) {
              final pctVal = total > 0
                  ? ((item.amount / total) * 100).round()
                  : 0;
              return _buildMacOsRevenueItem(
                label: item.category,
                amount: '₹${_formatNumber(item.amount)}',
                pct: '$pctVal%',
              );
            }),
        ],
      ),
    );
  }

  Widget _buildMacOsRevenueItem({
    required String label,
    required String amount,
    required String pct,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      amount,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                        fontFeatures: [FontFeature.tabularFigures()],
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: pct == '0%'
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    pct,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: pct == '0%'
                          ? const Color(0xFF64748B)
                          : const Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMacOsExpenseBreakdown() {
    final plState = ref.read(accountingStateProvider).profitLoss;
    final items = _derivedExpenseBreakdown;
    final total = plState.data.totalExpenses > 0
        ? plState.data.totalExpenses
        : items.fold<double>(0.0, (s, e) => s + e.amount);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x05000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.arrowDownRight,
                        color: Color(0xFFEF4444),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Flexible(
                      child: Text(
                        'Expense Breakdown',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${items.length} ${items.length == 1 ? 'Category' : 'Categories'}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 16),
          if (items.isEmpty)
            _buildAccountingInlineState(
              isLoading: plState.isLoading,
              error: plState.hasError ? plState.error : null,
              emptyMessage: 'No expense records for this period.',
              onRetry: () => ref
                  .read(accountingStateProvider.notifier)
                  .loadTabIfNeeded(0, force: true),
            )
          else
            ...items.map((item) {
              final pctVal = total > 0
                  ? ((item.amount / total) * 100).round()
                  : 0;
              return _buildMacOsExpenseItem(
                label: item.category,
                amount: '₹${_formatNumber(item.amount)}',
                pct: '$pctVal%',
              );
            }),
        ],
      ),
    );
  }

  Widget _buildMacOsExpenseItem({
    required String label,
    required String amount,
    required String pct,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFFFEE2E2)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF991B1B),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      amount,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                        fontFeatures: [FontFeature.tabularFigures()],
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: pct == '0%'
                        ? const Color(0xFFFDE8E8)
                        : const Color(0xFFFECDD3),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    pct,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // MAIN BUILD
  // ══════════════════════════════════════════════════════════════════════════
  Future<void> _selectTab(int index) async {
    if (index == 1 || index == 5 || index == 6) {
      try {
        await ref.read(subscriptionAccessProvider).requireTier(
          BusinessTier.standard, _tabLabels[index],
        );
      } on SubscriptionLimitException catch (error) {
        if (mounted) await showSubscriptionLimit(context, error);
        return;
      }
      if (!mounted) return;
    }
    setState(() => _activeTab = index);
    ref.read(accountingStateProvider.notifier).loadTabIfNeeded(index);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(accountingStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 900;
    final platform = Theme.of(context).platform;
    final isDesktop =
        !isMobile ||
        screenWidth >= 900 ||
        AppColors.isDesktopPlatform(context);

    // Modernized Desktop Finance Dashboard
    if (isDesktop) {
      return _buildMacOsLayout(context, screenWidth);
    }

    // ─── MOBILE OS REDESIGNED VIEW (Matching Reports / Barcode / Marketing) ───
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 84),
        child: FloatingActionButton.extended(
          onPressed: () => _openRecordEntryModal(context),
          backgroundColor: const Color(0xFF166534),
          elevation: 4,
          icon: const Icon(LucideIcons.plus, color: Colors.white, size: 18),
          label: const Text(
            'Record Entry',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ─── HERO SUMMARY CARD (Accounting Style Header) ───
          SliverToBoxAdapter(
            child: _buildMobileHeroSummary()
                .animate()
                .fadeIn(duration: 400.ms)
                .slideY(begin: -0.05, end: 0),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 6)),

          // ─── STICKY TAB NAVIGATION BAR ───
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyTabNavDelegate(
              height: 42,
              child: Container(
                color: const Color(0xFFF8FAFC),
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: _buildMobileTabNav(),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 6)),

          // ─── MAIN CONTENT AREA ───
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 140),
            sliver: SliverToBoxAdapter(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: (details) {
                  final velocity = details.primaryVelocity ?? 0.0;
                  if (velocity < -250) {
                    if (_activeTab < 6) {
                      _changeMobileTab(_activeTab + 1);
                    }
                  } else if (velocity > 250) {
                    if (_activeTab > 0) {
                      _changeMobileTab(_activeTab - 1);
                    }
                  }
                },
                child: _buildActiveTabContent(true, screenWidth),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MOBILE HERO SUMMARY CARD (Matching Reports & Marketing)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMobileHeroSummary() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.heroGradientColors,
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
                        LucideIcons.calculator,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'FINANCE & GENERAL LEDGER',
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                    const SizedBox(width: 3),
                    Text(
                      'LIVE AUDIT',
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
          // Horizontal scrollable KPI chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildHeroKpiChip(
                  'Gross Revenue',
                  '₹${_formatNumber(_grossRevenue)}',
                  LucideIcons.trendingUp,
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Total Expenses',
                  '₹${_formatNumber(_totalExpenses)}',
                  LucideIcons.trendingDown,
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Net Profit',
                  '₹${_formatNumber(_netProfit)}',
                  LucideIcons.lineChart,
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'GST Payable',
                  '₹${_formatNumber(_gstPayable)}',
                  LucideIcons.percent,
                ),
              ],
            ),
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
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: Colors.white),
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
                  fontSize: 10.5,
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

  // ═══════════════════════════════════════════════════════════════
  // MOBILE STICKY TAB NAVIGATION (Matching Reports / Marketing)
  // ═══════════════════════════════════════════════════════════════
  void _changeMobileTab(int index) {
    if (index < 0 || index > 6) return;
    _selectTab(index);
    if (_mobileTabScrollController.hasClients) {
      final approxTabWidth = 105.0;
      final target = (index * approxTabWidth) - 50.0;
      _mobileTabScrollController.animateTo(
        target.clamp(0.0, _mobileTabScrollController.position.maxScrollExtent),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    }
  }

  Widget _buildMobileTabNav() {
    final tabs = [
      const _AccountingTabItem('P & L', LucideIcons.lineChart),
      const _AccountingTabItem('Balance Sheet', LucideIcons.scale),
      const _AccountingTabItem(
        'Receivables & Payables',
        LucideIcons.arrowLeftRight,
      ),
      const _AccountingTabItem('Expenses', LucideIcons.trendingDown),
      const _AccountingTabItem('Cash & Bank', LucideIcons.wallet),
      const _AccountingTabItem('GST', LucideIcons.percent),
      const _AccountingTabItem('Day Book', LucideIcons.bookOpen),
    ];

    return SizedBox(
      height: 38,
      child: SingleChildScrollView(
        controller: _mobileTabScrollController,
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
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF166534)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF166534)
                              : const Color(0xFFE5E7EB),
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xFF166534,
                                  ).withValues(alpha: 0.2),
                                  blurRadius: 6,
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
                            size: 12,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF6B7280),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            tabs[index].label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF374151),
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

  Widget _buildMobileSectionFooter(int currentIndex) {
    const tabs = [
      _AccountingTabItem('P & L', LucideIcons.lineChart),
      _AccountingTabItem('Balance Sheet', LucideIcons.scale),
      _AccountingTabItem('Receivables & Payables', LucideIcons.arrowLeftRight),
      _AccountingTabItem('Expenses', LucideIcons.trendingDown),
      _AccountingTabItem('Cash & Bank', LucideIcons.wallet),
      _AccountingTabItem('GST', LucideIcons.percent),
      _AccountingTabItem('Day Book', LucideIcons.bookOpen),
    ];

    final hasPrev = currentIndex > 0;
    final hasNext = currentIndex < tabs.length - 1;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (hasPrev)
            Expanded(
              child: InkWell(
                onTap: () => _changeMobileTab(currentIndex - 1),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x06000000),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.chevronLeft,
                        size: 14,
                        color: Color(0xFF166534),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'PREVIOUS',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF94A3B8),
                                letterSpacing: 0.5,
                              ),
                            ),
                            Text(
                              '‹ ${tabs[currentIndex - 1].label}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            const Spacer(),
          const SizedBox(width: 10),
          if (hasNext)
            Expanded(
              child: InkWell(
                onTap: () => _changeMobileTab(currentIndex + 1),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x06000000),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'NEXT',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF94A3B8),
                                letterSpacing: 0.5,
                              ),
                            ),
                            Text(
                              '${tabs[currentIndex + 1].label} ›',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 14,
                        color: Color(0xFF166534),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            const Spacer(),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MACOS SOFT UI BENTO HERO
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMacOsBentoHero(bool isMobile) {
    return MacOsSoftUiBentoHero(
      title: 'Accounting & Ledger',
      mainValue: '₹${_formatNumber(_netProfit)}',
      subtitle: 'Compliance-ready financial management and GST reporting',
      badgeText: 'AUDIT SYNCED',
      badgeIcon: LucideIcons.receiptText,
      isMobile: isMobile,
      chips: [
        MacOsBentoHeroChip(
          label: 'Gross Revenue',
          value: '₹${_formatNumber(_grossRevenue)}',
          icon: LucideIcons.trendingUp,
          accentColor: const Color(0xFF166534),
        ),
        MacOsBentoHeroChip(
          label: 'Total Expenses',
          value: '₹${_formatNumber(_totalExpenses)}',
          icon: LucideIcons.trendingDown,
          accentColor: const Color(0xFFEF4444),
        ),
        MacOsBentoHeroChip(
          label: 'GST Payable',
          value: '₹${_formatNumber(_gstPayable)}',
          icon: LucideIcons.percent,
          accentColor: const Color(0xFF2563EB),
        ),
        MacOsBentoHeroChip(
          label: 'Combined Balance',
          value: '₹${_formatNumber(_combinedBalance)}',
          icon: LucideIcons.wallet,
          accentColor: const Color(0xFFD97706),
        ),
      ],
      trailingAction: ElevatedButton.icon(
        onPressed: () => _openRecordEntryModal(context),
        icon: const Icon(LucideIcons.plus, size: 14),
        label: const Text(
          'Record Entry',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF166534),
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 1. PAGE HEADER
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildPageHeader(bool isMobile) {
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
                  color: const Color(0xFFE11D48), // Magenta/rose square
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.fileText,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Accounting',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Compliance-ready financial management and GST reporting.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _openRecordEntryModal(context),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text(
                'Record Entry',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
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
              child: const Icon(
                LucideIcons.fileText,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Accounting',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.4,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Compliance-ready financial management and GST reporting.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ],
        ),
        ElevatedButton.icon(
          onPressed: () => _openRecordEntryModal(context),
          icon: const Icon(LucideIcons.plus, size: 16),
          label: const Text(
            'Record Entry',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 2. TOP 4 BENTO METRIC CARDS
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildTopMetrics(double screenWidth) {
    final card1 = _buildTopKpiCard(
      label: 'GROSS REVENUE',
      value: '₹${_formatNumber(_grossRevenue)}',
      accentColor: const Color(0xFF8B5CF6), // Purple
      iconBgColor: const Color(0xFFF3E8FF),
      iconWidget: const Icon(
        LucideIcons.trendingUp,
        color: Color(0xFF8B5CF6),
        size: 18,
      ),
    );

    final card2 = _buildTopKpiCard(
      label: 'TOTAL EXPENSES',
      value: '₹${_formatNumber(_totalExpenses)}',
      accentColor: const Color(0xFFEF4444), // Red
      iconBgColor: const Color(0xFFFEE2E2),
      iconWidget: const Icon(
        LucideIcons.trendingDown,
        color: Color(0xFFEF4444),
        size: 18,
      ),
    );

    final card3 = _buildTopKpiCard(
      label: 'NET PROFIT',
      value: '₹${_formatNumber(_netProfit)}',
      accentColor: const Color(0xFF0EA5E9), // Cyan / Sky
      iconBgColor: const Color(0xFFE0F2FE),
      iconWidget: const Text(
        '₹',
        style: TextStyle(
          color: Color(0xFF0284C7),
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    final card4 = _buildTopKpiCard(
      label: 'GST PAYABLE',
      value: '₹${_formatNumber(_gstPayable)}',
      accentColor: const Color(0xFF10B981), // Mint / Green
      iconBgColor: const Color(0xFFDCFCE7),
      iconWidget: const Icon(
        LucideIcons.shieldCheck,
        color: Color(0xFF10B981),
        size: 18,
      ),
      onTap: () => ref.read(navigationProvider.notifier).setRoute(AppRoute.gst),
    );

    // Wide screen: 4 cards in a single row
    if (screenWidth >= 1100) {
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
    }

    // Tablet / Medium screen: 2x2 grid
    if (screenWidth >= 650) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: card1),
              const SizedBox(width: 14),
              Expanded(child: card2),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: card3),
              const SizedBox(width: 14),
              Expanded(child: card4),
            ],
          ),
        ],
      );
    }

    // Mobile: Stacked vertically
    return Column(
      children: [
        card1,
        const SizedBox(height: 12),
        card2,
        const SizedBox(height: 12),
        card3,
        const SizedBox(height: 12),
        card4,
      ],
    );
  }

  Widget _buildTopKpiCard({
    required String label,
    required String value,
    required Color accentColor,
    required Color iconBgColor,
    required Widget iconWidget,
    VoidCallback? onTap,
  }) {
    return AppKpiCard(
      label: label,
      value: value,
      accentColor: accentColor,
      iconBgColor: iconBgColor,
      icon: iconWidget,
      statusText: 'LIVE POSITION',
      onTap: onTap,
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 3. TAB PILLS NAVIGATION
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildTabPills(bool isMobile) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: List.generate(_tabLabels.length, (index) {
          final isSelected = _activeTab == index;

          // Color coding matching Image 1, 2, 3, 4, 5
          Color selectedBg;
          if (index == 0) {
            selectedBg = const Color(
              0xFF4F46E5,
            ); // Indigo for P & L (Image 1 & 2)
          } else if (index == 1) {
            selectedBg = const Color(
              0xFF2563EB,
            ); // Blue for Balance Sheet (Image 3)
          } else if (index == 2) {
            selectedBg = const Color(
              0xFF7C3AED,
            ); // Purple for Receivables & Payables (Image 4 & 5)
          } else if (index == 3) {
            selectedBg = const Color(0xFFEF4444); // Red for Expenses
          } else if (index == 4) {
            selectedBg = const Color(0xFFF59E0B); // Amber for Cash & Bank
          } else if (index == 5) {
            selectedBg = const Color(0xFF059669); // Emerald for GST
          } else if (index == 6) {
            selectedBg = const Color(0xFF3B5998); // Slate for Day Book
          } else {
            selectedBg = const Color(0xFF166534); // Forest Green for others
          }

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => _selectTab(index),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? selectedBg : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? selectedBg : const Color(0xFFE2E8F0),
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: selectedBg.withValues(alpha: 0.25),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : const [
                          BoxShadow(
                            color: Color(0x04000000),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                ),
                child: Text(
                  _tabLabels[index],
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 4. CONTENT ROUTER
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildActiveTabContent(bool isMobile, double screenWidth) {
    Widget content;
    switch (_activeTab) {
      case 0:
        content = _buildPLTab(isMobile, screenWidth);
        break;
      case 1:
        content = _buildBalanceSheetTab(isMobile, screenWidth);
        break;
      case 2:
        content = _buildReceivablesPayablesTab(isMobile, screenWidth);
        break;
      case 3:
        content = _buildExpensesTab(isMobile);
        break;
      case 4:
        content = _buildCashBankTab(isMobile, screenWidth);
        break;
      case 5:
        content = _buildGSTTab(isMobile, screenWidth);
        break;
      case 6:
        content = _buildDayBookTab(isMobile, screenWidth);
        break;
      default:
        content = _buildPLTab(isMobile, screenWidth);
        break;
    }

    if (!isMobile) {
      return content;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        content,
        const SizedBox(height: 12),
        _buildMobileSectionFooter(_activeTab),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 4: CASH & BANK (IMAGE 1)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildCashBankTab(bool isMobile, double screenWidth) {
    // 4 Sub-metrics / Action cards:
    // 1. TOTAL CASH (₹0)
    // 2. TOTAL BANK BALANCE (₹5,05,000)
    // 3. TOTAL AVAILABLE FUNDS (₹5,05,000)
    // 4. ADD NEW BANK (Button)
    final cashCard = _buildCashBankMetricCard(
      label: 'TOTAL CASH',
      value: '₹${_formatNumber(_totalCashBalance)}',
      labelColor: const Color(0xFF16A34A),
      valueColor: const Color(0xFF15803D),
      bgColor: const Color(0xFFF0FDF4),
      borderColor: const Color(0xFFDCFCE7),
    );

    final bankCard = _buildCashBankMetricCard(
      label: 'TOTAL BANK BALANCE',
      value: '₹${_formatNumber(_totalBankBalance)}',
      labelColor: const Color(0xFF2563EB),
      valueColor: const Color(0xFF1D4ED8),
      bgColor: const Color(0xFFEFF6FF),
      borderColor: const Color(0xFFBFDBFE),
    );

    final fundsCard = _buildCashBankMetricCard(
      label: 'TOTAL AVAILABLE FUNDS',
      value: '₹${_formatNumber(_totalAvailableFunds)}',
      labelColor: const Color(0xFF4F46E5),
      valueColor: const Color(0xFF4338CA),
      bgColor: const Color(0xFFEEF2FF),
      borderColor: const Color(0xFFC7D2FE),
    );

    final addBankCard = InkWell(
      onTap: () => _openAddBankModal(context),
      borderRadius: BorderRadius.circular(isMobile ? 12 : 14),
      child: Container(
        constraints: BoxConstraints(minHeight: isMobile ? 64 : 84),
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 12 : 16,
          vertical: isMobile ? 8 : 12,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1F2),
          borderRadius: BorderRadius.circular(isMobile ? 12 : 14),
          border: Border.all(color: const Color(0xFFFECDD3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '+ ADD NEW BANK (${_bankAccounts.length}/10)',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isMobile ? 11.5 : 13,
                fontWeight: FontWeight.w800,
                color: const Color(0xFFDC2626),
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Limit: 5-10 accounts',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );

    Widget subCardsLayout;
    if (screenWidth >= 1050) {
      subCardsLayout = Row(
        children: [
          Expanded(child: cashCard),
          const SizedBox(width: 14),
          Expanded(child: bankCard),
          const SizedBox(width: 14),
          Expanded(child: fundsCard),
          const SizedBox(width: 14),
          Expanded(child: addBankCard),
        ],
      );
    } else if (screenWidth >= 600) {
      subCardsLayout = Column(
        children: [
          Row(
            children: [
              Expanded(child: cashCard),
              const SizedBox(width: 14),
              Expanded(child: bankCard),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: fundsCard),
              const SizedBox(width: 14),
              Expanded(child: addBankCard),
            ],
          ),
        ],
      );
    } else {
      subCardsLayout = Column(
        children: [
          Row(
            children: [
              Expanded(child: cashCard),
              const SizedBox(width: 8),
              Expanded(child: bankCard),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: fundsCard),
              const SizedBox(width: 8),
              Expanded(child: addBankCard),
            ],
          ),
        ],
      );
    }

    // Accounts Overview Header Bar + Show: [3] [6] [All] (Image 4)
    final visibleAccounts = _cashBankShowLimit == null
        ? _bankAccounts
        : _bankAccounts.take(_cashBankShowLimit!).toList();

    final accountsHeaderBar = Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Accounts Overview',
              style: TextStyle(
                fontSize: isMobile ? 14 : 15.5,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                '${_bankAccounts.length} Total',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF475569),
                ),
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Show:',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(width: 6),
            for (final opt in [(3, '3'), (6, '6'), (null, 'All')]) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: InkWell(
                  onTap: () => setState(() => _cashBankShowLimit = opt.$1),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _cashBankShowLimit == opt.$1
                          ? const Color(0xFFEEF2FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _cashBankShowLimit == opt.$1
                            ? const Color(0xFF6366F1)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Text(
                      opt.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _cashBankShowLimit == opt.$1
                            ? const Color(0xFF4F46E5)
                            : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );

    // Responsive 3-column Bank Accounts Grid (Image 4)
    final bankCardsGrid = visibleAccounts.isEmpty
        ? Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Text(
                'No bank or cash accounts added yet.',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
        : LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 900
                  ? 3
                  : (constraints.maxWidth >= 560 ? 2 : 1);
              final spacing = 14.0;
              final cardWidth =
                  (constraints.maxWidth - (spacing * (cols - 1))) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (int i = 0; i < visibleAccounts.length; i++)
                    SizedBox(
                      width: cardWidth,
                      child: _buildBankAccountCard(
                        visibleAccounts[i],
                        i == 0,
                        isMobile,
                      ),
                    ),
                ],
              );
            },
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        subCardsLayout,
        SizedBox(height: isMobile ? 14 : 20),
        SizedBox(width: double.infinity, child: accountsHeaderBar),
        SizedBox(height: isMobile ? 10 : 14),
        bankCardsGrid,
      ],
    );
  }

  Widget _buildCashBankMetricCard({
    required String label,
    required String value,
    required Color labelColor,
    required Color valueColor,
    required Color bgColor,
    required Color borderColor,
  }) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: labelColor,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: valueColor,
                letterSpacing: -0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBankAccountCard(
    _BankAccountData bank,
    bool isPrimaryCard, [
    bool isMobile = false,
  ]) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(
          color: isPrimaryCard
              ? const Color(0xFF3B82F6)
              : const Color(0xFFE2E8F0),
          width: isPrimaryCard ? 1.5 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Bank Icon + 3 dots menu
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  LucideIcons.landmark,
                  color: Color(0xFF2563EB),
                  size: 18,
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(
                  LucideIcons.moreHorizontal,
                  color: Color(0xFF94A3B8),
                  size: 18,
                ),
                onSelected: (val) {
                  if (val == 'history') {
                    _openBankHistoryModal(context, bank);
                  } else if (val == 'delete') {
                    setState(
                      () => _bankAccounts.removeWhere((b) => b.id == bank.id),
                    );
                    AppSnackbar.show(
                      context,
                      'Bank account removed',
                      type: SnackType.info,
                    );
                  }
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(
                    value: 'history',
                    child: Text('View Statements'),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete Account',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Account Name
          Text(
            bank.name,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),

          // Holder / Branch
          Text(
            bank.holder,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 14),

          // Total Income row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Total Income:',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '₹${_formatNumber(bank.income)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF16A34A),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Total Expenses row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Total Expenses:',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '₹${_formatNumber(bank.expenses)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Last Transaction row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Last Transaction:',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    bank.lastTxn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Bottom row: BALANCE & History Button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'BALANCE',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '₹${_formatNumber(bank.balance)}',
                        style: TextStyle(
                          fontSize: isMobile ? 17 : 20,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF2563EB),
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isPrimaryCard)
                ElevatedButton(
                  onPressed: () => _openBankHistoryModal(context, bank),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 12 : 18,
                      vertical: isMobile ? 6 : 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'History',
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                OutlinedButton(
                  onPressed: () => _openBankHistoryModal(context, bank),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    backgroundColor: const Color(0xFFF8FAFC),
                    foregroundColor: const Color(0xFF2563EB),
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 12 : 18,
                      vertical: isMobile ? 6 : 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'History',
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 5: GST (IMAGE 2)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildGSTTab(bool isMobile, double screenWidth) {
    final s = ref.read(accountingStateProvider);
    final gstState = s.gstReconciliations;
    final bs = s.balanceSheet.data;

    if (gstState.isLoading && !gstState.isLoaded) {
      return _buildAccountingInlineState(
        isLoading: true,
        error: null,
        onRetry: () {},
      );
    }
    if (gstState.hasError && !gstState.isLoaded) {
      return _buildAccountingInlineState(
        isLoading: false,
        error: gstState.error,
        onRetry: () => ref
            .read(accountingStateProvider.notifier)
            .loadTabIfNeeded(5, force: true),
      );
    }

    final recs = gstState.data;
    final gstr1 = recs.cast<GstReconciliationModel?>().firstWhere(
      (r) =>
          r!.returnType.toUpperCase().contains('GSTR-1') ||
          r.returnType.toUpperCase().contains('GSTR1'),
      orElse: () => recs.isNotEmpty ? recs.first : null,
    );
    final gstr3b = recs.cast<GstReconciliationModel?>().firstWhere(
      (r) =>
          r!.returnType.toUpperCase().contains('GSTR-3B') ||
          r.returnType.toUpperCase().contains('GSTR3B'),
      orElse: () => recs.length > 1 ? recs[1] : null,
    );
    final totalItc = recs.fold<double>(0.0, (sum, r) => sum + r.inputTaxCredit);
    final periodLabel = gstr1?.period.isNotEmpty == true
        ? 'Period: ${gstr1!.period}'
        : 'Current Period';

    final gstr1Card = _buildGstBentoCard(
      title: 'GSTR-1 Summary',
      period: periodLabel,
      badgeText: gstr1?.filingStatus.isNotEmpty == true
          ? gstr1!.filingStatus
          : (recs.isEmpty ? 'No Data' : 'Available'),
      badgeColor: const Color(0xFFD97706),
      badgeBgColor: const Color(0xFFFEF3C7),
      amount: '₹${_formatNumber(gstr1?.gstPayable ?? bs.gstPayable)}',
      isMobile: isMobile,
      onViewDetail: () =>
          ref.read(navigationProvider.notifier).setRoute(AppRoute.gst),
    );

    final gstr3bCard = _buildGstBentoCard(
      title: 'GSTR-3B Summary',
      period: gstr3b?.period.isNotEmpty == true
          ? 'Period: ${gstr3b!.period}'
          : periodLabel,
      badgeText: gstr3b?.filingStatus.isNotEmpty == true
          ? gstr3b!.filingStatus
          : (recs.isEmpty ? 'No Data' : 'Available'),
      badgeColor: const Color(0xFFD97706),
      badgeBgColor: const Color(0xFFFEF3C7),
      amount: '₹${_formatNumber(gstr3b?.gstPayable ?? 0.0)}',
      isMobile: isMobile,
      onViewDetail: () =>
          ref.read(navigationProvider.notifier).setRoute(AppRoute.gst),
    );

    final itcCard = _buildGstBentoCard(
      title: 'ITC Summary',
      period: periodLabel,
      badgeText: recs.isNotEmpty ? 'From Reconciliations' : 'No Data',
      badgeColor: const Color(0xFFD97706),
      badgeBgColor: const Color(0xFFFEF3C7),
      amount: '₹${_formatNumber(totalItc)}',
      isMobile: isMobile,
      onViewDetail: () =>
          ref.read(navigationProvider.notifier).setRoute(AppRoute.gst),
    );

    if (screenWidth >= 980) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: gstr1Card),
          const SizedBox(width: 16),
          Expanded(child: gstr3bCard),
          const SizedBox(width: 16),
          Expanded(child: itcCard),
        ],
      );
    }

    return Column(
      children: [
        if (isMobile)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x12000000),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    LucideIcons.percent,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Full GST Compliance Portal',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'File GSTR-1, GSTR-3B & Reconcile GSTR-2A/2B',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => ref
                      .read(navigationProvider.notifier)
                      .setRoute(AppRoute.gst),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF166534),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    elevation: 0,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  icon: const Icon(LucideIcons.arrowRight, size: 12),
                  label: const Text(
                    'Open',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        gstr1Card,
        const SizedBox(height: 14),
        gstr3bCard,
        const SizedBox(height: 14),
        itcCard,
      ],
    );
  }

  Widget _buildGstBentoCard({
    required String title,
    required String period,
    required String badgeText,
    required Color badgeColor,
    required Color badgeBgColor,
    required String amount,
    required VoidCallback onViewDetail,
    bool isMobile = false,
  }) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: File icon + Status badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: isMobile ? 30 : 36,
                height: isMobile ? 30 : 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  LucideIcons.fileText,
                  color: const Color(0xFF2563EB),
                  size: isMobile ? 15 : 18,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 8 : 10,
                  vertical: isMobile ? 3 : 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBgColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: isMobile ? 9.5 : 10.5,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 10 : 16),

          // Title
          Text(
            title,
            style: TextStyle(
              fontSize: isMobile ? 13.5 : 15,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),

          // Period
          Text(
            period,
            style: TextStyle(
              fontSize: isMobile ? 10.5 : 11.5,
              color: const Color(0xFF64748B),
            ),
          ),
          SizedBox(height: isMobile ? 14 : 22),

          // Bottom Row: Amount + VIEW DETAIL link
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    amount,
                    style: TextStyle(
                      fontSize: isMobile ? 16 : 18,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF2563EB),
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onViewDetail,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    'VIEW DETAIL',
                    style: TextStyle(
                      fontSize: isMobile ? 10 : 11,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF2563EB),
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 6: DAY BOOK TABLE (IMAGE 3)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildDayBookTab(bool isMobile, double screenWidth) {
    final ledgerState = ref.read(accountingStateProvider).ledgerEntries;
    if (ledgerState.isLoading && _dayBookRecords.isEmpty) {
      return _buildAccountingInlineState(
        isLoading: true,
        error: null,
        onRetry: () {},
      );
    }
    if (ledgerState.hasError && _dayBookRecords.isEmpty) {
      return _buildAccountingInlineState(
        isLoading: false,
        error: ledgerState.error,
        onRetry: () => ref
            .read(accountingStateProvider.notifier)
            .loadTabIfNeeded(6, force: true),
      );
    }
    if (!isMobile && _dayBookRecords.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: _buildAccountingInlineState(
          isLoading: false,
          error: null,
          emptyMessage: 'No ledger transactions recorded yet.',
          onRetry: () {},
        ),
      );
    }
    final tableWidget = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1.0),
        boxShadow: const [],
      ),
      clipBehavior: Clip.antiAlias,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: math.max(
                screenWidth - (isMobile ? 24 : 56),
                isMobile ? 620 : 750,
              ),
            ),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
              dataRowMinHeight: isMobile ? 48 : 50,
              dataRowMaxHeight: isMobile ? 52 : 54,
              headingRowHeight: isMobile ? 42 : 46,
              horizontalMargin: isMobile ? 14 : 20,
              columnSpacing: isMobile ? 18 : 28,
              border: const TableBorder(
                horizontalInside: BorderSide(
                  color: Color(0xFFF1F5F9),
                  width: 1.0,
                ),
              ),
              columns: [
                DataColumn(
                  label: _buildSortableHeader('DATE', 'date'),
                  onSort: (columnIndex, ascending) => _sortDayBook('date'),
                ),
                DataColumn(
                  label: _buildSortableHeader('CATEGORY', 'category'),
                  onSort: (columnIndex, ascending) => _sortDayBook('category'),
                ),
                DataColumn(
                  label: _buildSortableHeader('MODE', 'mode'),
                  onSort: (columnIndex, ascending) => _sortDayBook('mode'),
                ),
                DataColumn(
                  label: _buildSortableHeader('TYPE', 'type'),
                  onSort: (columnIndex, ascending) => _sortDayBook('type'),
                ),
                DataColumn(
                  label: _buildSortableHeader('AMOUNT', 'amount'),
                  numeric: true,
                  onSort: (columnIndex, ascending) => _sortDayBook('amount'),
                ),
              ],
              rows: _pagedDayBookRecords.map((item) {
                final isExpense = item.type == 'EXPENSE';

                // Row background: special soft pink tint if item.isSpecialHighlight
                final rowBgColor = item.isSpecialHighlight
                    ? const Color(0xFFFDF2F8)
                    : Colors.white;

                return DataRow(
                  color: WidgetStateProperty.all(rowBgColor),
                  cells: [
                    // DATE
                    DataCell(
                      Text(
                        item.date,
                        style: TextStyle(
                          fontSize: isMobile ? 12 : 12.5,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF475569),
                        ),
                      ),
                    ),

                    // CATEGORY
                    DataCell(
                      Text(
                        item.category,
                        style: TextStyle(
                          fontSize: isMobile ? 12.5 : 13,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),

                    // MODE (Pill)
                    DataCell(
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 8 : 10,
                          vertical: isMobile ? 3 : 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.mode,
                          style: TextStyle(
                            fontSize: isMobile ? 10.5 : 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ),

                    // TYPE (Pill with arrow)
                    DataCell(
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 8 : 10,
                          vertical: isMobile ? 3 : 4,
                        ),
                        decoration: BoxDecoration(
                          color: isExpense
                              ? const Color(0xFFFEE2E2)
                              : const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isExpense ? '↘ ' : '↗ ',
                              style: TextStyle(
                                fontSize: isMobile ? 10.5 : 11,
                                fontWeight: FontWeight.bold,
                                color: isExpense
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF15803D),
                              ),
                            ),
                            Text(
                              item.type,
                              style: TextStyle(
                                fontSize: isMobile ? 10 : 10.5,
                                fontWeight: FontWeight.w800,
                                color: isExpense
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF15803D),
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // AMOUNT
                    DataCell(
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '₹${_formatIndianCurrency(item.amount)}',
                          style: TextStyle(
                            fontSize: isMobile ? 12.5 : 13.5,
                            fontWeight: FontWeight.w800,
                            color: isExpense
                                ? const Color(0xFFDC2626)
                                : const Color(0xFF15803D),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );

    if (!isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tableWidget,
          _buildPaginationFooter(
            totalItems: _dayBookRecords.length,
            currentPage: _dayBookCurrentPage,
            pageSize: _dayBookPageSize,
            itemLabel: 'entries',
            onPageChanged: (p) => setState(() => _dayBookCurrentPage = p),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 2, right: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: const [
                  Icon(
                    LucideIcons.arrowLeftRight,
                    size: 12,
                    color: Color(0xFF64748B),
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Swipe horizontally to view all columns',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${_dayBookRecords.length} records',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
        ),
        tableWidget,
      ],
    );
  }

  Widget _buildMobileDayBookCardList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sort & Filter Bar
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _buildMobileSortChip('DATE', 'date'),
              const SizedBox(width: 6),
              _buildMobileSortChip('CATEGORY', 'category'),
              const SizedBox(width: 6),
              _buildMobileSortChip('MODE', 'mode'),
              const SizedBox(width: 6),
              _buildMobileSortChip('TYPE', 'type'),
              const SizedBox(width: 6),
              _buildMobileSortChip('AMOUNT', 'amount'),
            ],
          ),
        ),
        const SizedBox(height: 10),

        if (_dayBookRecords.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: const [
                Icon(LucideIcons.bookOpen, size: 32, color: Color(0xFF94A3B8)),
                SizedBox(height: 10),
                Text(
                  'No transactions recorded in Day Book.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          )
        else
          ..._dayBookRecords.map((item) {
            final isExpense = item.type == 'EXPENSE';
            final rowBgColor = item.isSpecialHighlight
                ? const Color(0xFFFDF2F8)
                : Colors.white;
            final borderColor = item.isSpecialHighlight
                ? const Color(0xFFFBCFE8)
                : const Color(0xFFE2E8F0);

            final formattedAmount =
                item.amount.truncateToDouble() == item.amount
                ? item.amount.toInt().toString()
                : item.amount.toStringAsFixed(2);

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: rowBgColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x06000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.category,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${isExpense ? '-' : '+'}₹$formattedAmount',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isExpense
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF15803D),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.calendar,
                            size: 12,
                            color: Color(0xFF64748B),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            item.date,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Mode badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              item.mode,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                          // Type badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isExpense
                                  ? const Color(0xFFFEE2E2)
                                  : const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  isExpense ? '↘ ' : '↗ ',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isExpense
                                        ? const Color(0xFFDC2626)
                                        : const Color(0xFF15803D),
                                  ),
                                ),
                                Text(
                                  item.type,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: isExpense
                                        ? const Color(0xFFDC2626)
                                        : const Color(0xFF15803D),
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildMobileSortChip(String label, String colKey) {
    final isSelected = _sortColumn == colKey;
    return InkWell(
      onTap: () => _sortDayBook(colKey),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 3),
              Icon(
                _sortAscending
                    ? LucideIcons.chevronUp
                    : LucideIcons.chevronDown,
                size: 11,
                color: Colors.white,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSortableHeader(String title, String colKey) {
    final isSelected = _sortColumn == colKey;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: isSelected
                ? const Color(0xFF1E293B)
                : const Color(0xFF64748B),
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFFE2E8F0)
                : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFCBD5E1)
                  : const Color(0xFFE2E8F0),
              width: 0.8,
            ),
          ),
          child: Icon(
            isSelected
                ? (_sortAscending ? LucideIcons.arrowUp : LucideIcons.arrowDown)
                : LucideIcons.chevronDown,
            size: 10,
            color: isSelected
                ? const Color(0xFF0F172A)
                : const Color(0xFF94A3B8),
          ),
        ),
      ],
    );
  }

  void _sortDayBook(String colKey) {
    setState(() {
      if (_sortColumn == colKey) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumn = colKey;
        _sortAscending = true;
      }
    });
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 0: P & L (IMAGES 1 & 2)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildPLTab(bool isMobile, double screenWidth) {
    final plState = ref.read(accountingStateProvider).profitLoss;
    final revItems = _derivedRevenueBreakdown;
    final expItems = _derivedExpenseBreakdown;
    final revTotal = plState.data.totalIncome > 0
        ? plState.data.totalIncome
        : revItems.fold<double>(0.0, (s, e) => s + e.amount);
    final expTotal = plState.data.totalExpenses > 0
        ? plState.data.totalExpenses
        : expItems.fold<double>(0.0, (s, e) => s + e.amount);

    final revenueCard = Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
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
                LucideIcons.arrowUpRight,
                color: const Color(0xFF10B981),
                size: isMobile ? 17 : 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Revenue Breakdown',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isMobile ? 14 : 16,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 12 : 18),
          if (revItems.isEmpty)
            _buildAccountingInlineState(
              isLoading: plState.isLoading,
              error: plState.hasError ? plState.error : null,
              emptyMessage: 'No revenue records for this period.',
              onRetry: () => ref
                  .read(accountingStateProvider.notifier)
                  .loadTabIfNeeded(0, force: true),
            )
          else
            ...revItems.map((item) {
              final pctVal = revTotal > 0
                  ? ((item.amount / revTotal) * 100).round()
                  : 0;
              return _buildPLRevenueItem(
                label: item.category,
                amount: '₹${_formatNumber(item.amount)}',
                pct: '$pctVal%',
                isMobile: isMobile,
              );
            }),
        ],
      ),
    );

    final expenseCard = Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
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
                LucideIcons.arrowDownRight,
                color: const Color(0xFFEF4444),
                size: isMobile ? 17 : 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Expense Breakdown',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isMobile ? 14 : 16,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 12 : 18),
          if (expItems.isEmpty)
            _buildAccountingInlineState(
              isLoading: plState.isLoading,
              error: plState.hasError ? plState.error : null,
              emptyMessage: 'No expense records for this period.',
              onRetry: () => ref
                  .read(accountingStateProvider.notifier)
                  .loadTabIfNeeded(0, force: true),
            )
          else
            ...expItems.map((item) {
              final pctVal = expTotal > 0
                  ? ((item.amount / expTotal) * 100).round()
                  : 0;
              return _buildPLExpenseItem(
                label: item.category,
                amount: '₹${_formatNumber(item.amount)}',
                pct: '$pctVal%',
                isMobile: isMobile,
              );
            }),
        ],
      ),
    );

    if (screenWidth >= 950) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 4, child: revenueCard),
          const SizedBox(width: 20),
          Expanded(flex: 5, child: expenseCard),
        ],
      );
    }

    return Column(
      children: [
        revenueCard,
        SizedBox(height: isMobile ? 12 : 20),
        expenseCard,
      ],
    );
  }

  Widget _buildPLRevenueItem({
    required String label,
    required String amount,
    required String pct,
    bool isMobile = false,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: isMobile ? 7 : 12),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 16,
        vertical: isMobile ? 8 : 14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isMobile ? 11.5 : 13.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF334155),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    amount,
                    style: TextStyle(
                      fontSize: isMobile ? 12 : 13.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '($pct)',
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF10B981),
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

  Widget _buildPLExpenseItem({
    required String label,
    required String amount,
    required String pct,
    bool isMobile = false,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: isMobile ? 6 : 10),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 16,
        vertical: isMobile ? 7 : 13,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
        border: Border.all(color: const Color(0xFFFEE2E2)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isMobile ? 11.5 : 13.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF991B1B),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    amount,
                    style: TextStyle(
                      fontSize: isMobile ? 12 : 13.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '($pct)',
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFEF4444),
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

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 1: BALANCE SHEET (IMAGE 3)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildBalanceSheetTab(bool isMobile, double screenWidth) {
    final bsState = ref.read(accountingStateProvider).balanceSheet;
    final bs = bsState.data;
    if (bsState.isLoading && !bsState.isLoaded) {
      return _buildAccountingInlineState(
        isLoading: true,
        error: null,
        onRetry: () {},
      );
    }
    if (bsState.hasError && !bsState.isLoaded) {
      return _buildAccountingInlineState(
        isLoading: false,
        error: bsState.error,
        onRetry: () => ref
            .read(accountingStateProvider.notifier)
            .loadTabIfNeeded(1, force: true),
      );
    }
    final assetsCard = Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 3),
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
                    Icon(
                      LucideIcons.briefcase,
                      color: const Color(0xFF2563EB),
                      size: isMobile ? 17 : 19,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Assets',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isMobile ? 14 : 16,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () => _openLedgerSettingsModal(context, 'Assets'),
                icon: Icon(
                  LucideIcons.settings,
                  color: const Color(0xFF94A3B8),
                  size: isMobile ? 15 : 17,
                ),
                tooltip: 'Asset Settings',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 12 : 18),
          _buildBalanceSheetRow(
            label: 'Cash in Hand',
            amount: '₹${_formatNumber(bs.cashInHand)}',
            isPink: false,
            isMobile: isMobile,
          ),
          _buildBalanceSheetRow(
            label: 'Bank Balance',
            amount: '₹${_formatNumber(bs.bankBalance)}',
            isPink: false,
            isMobile: isMobile,
          ),
          _buildBalanceSheetRow(
            label: 'Inventory Value',
            amount: '₹${_formatNumber(bs.inventoryValue)}',
            isPink: false,
            isMobile: isMobile,
          ),
          _buildBalanceSheetRow(
            label: 'Accounts Receivable',
            amount: '₹${_formatNumber(bs.accountsReceivable)}',
            isPink: false,
            isMobile: isMobile,
          ),
          _buildBalanceSheetRow(
            label: 'Fixed Assets',
            amount: '₹${_formatNumber(bs.fixedAssets)}',
            isPink: false,
            isMobile: isMobile,
          ),
          const SizedBox(height: 6),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 10 : 16,
              vertical: isMobile ? 9 : 15,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Total Assets',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isMobile ? 12.5 : 14,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF166534),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '₹${_formatNumber(bs.totalAssets)}',
                      style: TextStyle(
                        fontSize: isMobile ? 13 : 14.5,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF15803D),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final liabilitiesCard = Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 3),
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
                    Icon(
                      LucideIcons.scale,
                      color: const Color(0xFFEF4444),
                      size: isMobile ? 17 : 19,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Liabilities & Equity',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isMobile ? 14 : 16,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () =>
                    _openLedgerSettingsModal(context, 'Liabilities & Equity'),
                icon: Icon(
                  LucideIcons.settings,
                  color: const Color(0xFF94A3B8),
                  size: isMobile ? 15 : 17,
                ),
                tooltip: 'Liabilities Settings',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 12 : 18),
          _buildBalanceSheetRow(
            label: 'Accounts Payable',
            amount: '₹${_formatNumber(bs.accountsPayable)}',
            isPink: true,
            isMobile: isMobile,
          ),
          _buildBalanceSheetRow(
            label: 'GST Payable',
            amount: '₹${_formatNumber(bs.gstPayable)}',
            isPink: true,
            isMobile: isMobile,
          ),
          _buildBalanceSheetRow(
            label: 'Loans / Credit',
            amount: '₹${_formatNumber(bs.loansCredit)}',
            isPink: true,
            isMobile: isMobile,
          ),
          _buildBalanceSheetRow(
            label: "Owner's Equity",
            amount: '₹${_formatNumber(bs.ownersEquity)}',
            isPink: true,
            isMobile: isMobile,
          ),
          _buildBalanceSheetRow(
            label: 'Retained Earnings',
            amount: '₹${_formatNumber(bs.retainedEarnings)}',
            isPink: true,
            isMobile: isMobile,
          ),
          if (bs.otherLiabilities != 0)
            _buildBalanceSheetRow(
              label: 'Other Liabilities',
              amount: '₹${_formatNumber(bs.otherLiabilities)}',
              isPink: true,
              isMobile: isMobile,
            ),
          const SizedBox(height: 6),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 10 : 16,
              vertical: isMobile ? 9 : 15,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Total Liab. & Equity',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isMobile ? 12.5 : 14,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF991B1B),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '₹${_formatNumber(bs.totalLiabilitiesAndEquity)}',
                      style: TextStyle(
                        fontSize: isMobile ? 13 : 14.5,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF991B1B),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (screenWidth >= 950) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: assetsCard),
          const SizedBox(width: 20),
          Expanded(child: liabilitiesCard),
        ],
      );
    }

    return Column(
      children: [
        assetsCard,
        SizedBox(height: isMobile ? 12 : 20),
        liabilitiesCard,
      ],
    );
  }

  Widget _buildBalanceSheetRow({
    required String label,
    required String amount,
    required bool isPink,
    bool isMobile = false,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: isMobile ? 6 : 10),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 16,
        vertical: isMobile ? 8 : 14,
      ),
      decoration: BoxDecoration(
        color: isPink ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
        border: Border.all(
          color: isPink ? const Color(0xFFFEE2E2) : const Color(0xFFF1F5F9),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isMobile ? 11.5 : 13.5,
                fontWeight: FontWeight.w600,
                color: isPink
                    ? const Color(0xFF991B1B)
                    : const Color(0xFF334155),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                amount,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 2: RECEIVABLES & PAYABLES (IMAGES 4 & 5)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildReceivablesPayablesTab(bool isMobile, double screenWidth) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekEnd = today.add(const Duration(days: 7));

    double dueTodayAmt = 0.0;
    int dueTodayCount = 0;
    double dueWeekAmt = 0.0;
    int dueWeekCount = 0;
    final Set<String> customersWithDues = {};

    double bucketCurrent = 0.0;
    int bucketCurrentCount = 0;
    double bucket1to30 = 0.0;
    int bucket1to30Count = 0;
    double bucket31to60 = 0.0;
    int bucket31to60Count = 0;
    double bucket61to90 = 0.0;
    int bucket61to90Count = 0;
    double bucketAbove90 = 0.0;
    int bucketAbove90Count = 0;

    for (final inv in _invoicesList) {
      final pending = (inv['pendingAmount'] as num?)?.toDouble() ?? 0.0;
      if (pending <= 0) continue;
      final party = (inv['partyName'] ?? 'General Customer').toString().trim();
      if (party.isNotEmpty) customersWithDues.add(party);

      final dt = _parseInvoiceDueDate(inv['dueDate']?.toString());
      if (dt == null) {
        bucket1to30 += pending;
        bucket1to30Count++;
        continue;
      }
      final dueDay = DateTime(dt.year, dt.month, dt.day);
      final daysOverdue = today.difference(dueDay).inDays;

      if (dueDay == today) {
        dueTodayAmt += pending;
        dueTodayCount++;
      }
      if (!dueDay.isBefore(today) && !dueDay.isAfter(weekEnd)) {
        dueWeekAmt += pending;
        dueWeekCount++;
      }

      if (daysOverdue <= 0) {
        bucketCurrent += pending;
        bucketCurrentCount++;
      } else if (daysOverdue <= 30) {
        bucket1to30 += pending;
        bucket1to30Count++;
      } else if (daysOverdue <= 60) {
        bucket31to60 += pending;
        bucket31to60Count++;
      } else if (daysOverdue <= 90) {
        bucket61to90 += pending;
        bucket61to90Count++;
      } else {
        bucketAbove90 += pending;
        bucketAbove90Count++;
      }
    }

    // 1. Top Overdue Reminder Banner (Image 4 & 5)
    final overdueBanner = Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 16,
        vertical: isMobile ? 10 : 14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECDD3)),
      ),
      child: Row(
        children: [
          Icon(
            LucideIcons.bell,
            color: const Color(0xFFE11D48),
            size: isMobile ? 16 : 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'You have $_overdueInvoicesCount invoice(s) overdue for a total amount of ₹${_formatIndianCurrency(_overdueAmount)}. Please send reminders.',
              style: TextStyle(
                fontSize: isMobile ? 11.5 : 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFBE123C),
              ),
            ),
          ),
          if (_isLoadingReceivables)
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFFE11D48),
                ),
              ),
            ),
        ],
      ),
    );

    if (_showAllPartyView) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          overdueBanner,
          const SizedBox(height: 16),
          _buildCustomerOutstandingProfilesView(isMobile, screenWidth),
        ],
      );
    }

    // 2. 5 Mini Summary Cards (Image 4)
    final card1 = _buildRpMiniCard(
      label: 'TOTAL RECEIVABLES',
      value: '₹${_formatIndianCurrency(_totalReceivables)}',
      subtitle: '$_pendingInvoicesCount Pending Invoices',
      labelColor: const Color(0xFF7C3AED),
      valueColor: const Color(0xFF5B21B6),
      bgColor: const Color(0xFFF5F3FF),
      borderColor: const Color(0xFFDDD6FE),
      isMobile: isMobile,
    );

    final card2 = _buildRpMiniCard(
      label: 'OVERDUE AMOUNT',
      value: '₹${_formatIndianCurrency(_overdueAmount)}',
      subtitle: '$_overdueInvoicesCount Overdue Invoices',
      labelColor: const Color(0xFFDC2626),
      valueColor: const Color(0xFF991B1B),
      bgColor: const Color(0xFFFEF2F2),
      borderColor: const Color(0xFFFECACA),
      isMobile: isMobile,
    );

    final card3 = _buildRpMiniCard(
      label: 'DUE TODAY',
      value: '₹${_formatIndianCurrency(dueTodayAmt)}',
      subtitle: '$dueTodayCount Due Today',
      labelColor: const Color(0xFFCA8A04),
      valueColor: const Color(0xFF854D0E),
      bgColor: const Color(0xFFFEFCE8),
      borderColor: const Color(0xFFFEF08A),
      isMobile: isMobile,
    );

    final card4 = _buildRpMiniCard(
      label: 'DUE THIS WEEK',
      value: '₹${_formatIndianCurrency(dueWeekAmt)}',
      subtitle: '$dueWeekCount Due in 7 days',
      labelColor: const Color(0xFF0284C7),
      valueColor: const Color(0xFF0369A1),
      bgColor: const Color(0xFFF0F9FF),
      borderColor: const Color(0xFFBAE6FD),
      isMobile: isMobile,
    );

    final card5 = _buildRpMiniCard(
      label: 'CUSTOMERS WITH DUES',
      value: '${customersWithDues.length}',
      subtitle: 'Unique customer profiles',
      labelColor: const Color(0xFF16A34A),
      valueColor: const Color(0xFF15803D),
      bgColor: const Color(0xFFF0FDF4),
      borderColor: const Color(0xFFBBF7D0),
      isMobile: isMobile,
    );

    Widget miniCardsLayout;
    if (screenWidth >= 1150) {
      miniCardsLayout = Row(
        children: [
          Expanded(child: card1),
          const SizedBox(width: 12),
          Expanded(child: card2),
          const SizedBox(width: 12),
          Expanded(child: card3),
          const SizedBox(width: 12),
          Expanded(child: card4),
          const SizedBox(width: 12),
          Expanded(child: card5),
        ],
      );
    } else if (screenWidth >= 650) {
      miniCardsLayout = Column(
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
              const SizedBox(width: 12),
              Expanded(child: card5),
            ],
          ),
        ],
      );
    } else {
      miniCardsLayout = Column(
        children: [
          Row(
            children: [
              Expanded(child: card1),
              const SizedBox(width: 8),
              Expanded(child: card2),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: card3),
              const SizedBox(width: 8),
              Expanded(child: card4),
            ],
          ),
          const SizedBox(height: 8),
          card5,
        ],
      );
    }

    // 3. Lower Section: Left Aging Report + Right Party-wise Outstanding Table
    final agingReportCard = Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Aging Report (Receivables)',
            style: TextStyle(
              fontSize: isMobile ? 14 : 16,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: isMobile ? 10 : 16),
          // Multi-segment stacked aging bar
          Builder(
            builder: (context) {
              final totalAging =
                  bucketCurrent +
                  bucket1to30 +
                  bucket31to60 +
                  bucket61to90 +
                  bucketAbove90;
              if (totalAging <= 0) {
                return Container(
                  height: isMobile ? 8 : 10,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(5),
                  ),
                );
              }
              final segments = <(double, Color)>[
                (bucketCurrent, const Color(0xFF10B981)),
                (bucket1to30, const Color(0xFFF59E0B)),
                (bucket31to60, const Color(0xFFEF4444)),
                (bucket61to90, const Color(0xFFDC2626)),
                (bucketAbove90, const Color(0xFF991B1B)),
              ].where((s) => s.$1 > 0).toList();
              return ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  height: isMobile ? 8 : 10,
                  child: Row(
                    children: segments
                        .map(
                          (s) => Expanded(
                            flex: math.max(
                              1,
                              ((s.$1 / totalAging) * 1000).round(),
                            ),
                            child: Container(color: s.$2),
                          ),
                        )
                        .toList(),
                  ),
                ),
              );
            },
          ),
          SizedBox(height: isMobile ? 12 : 18),
          _buildAgingRow(
            dotColor: const Color(0xFF10B981),
            label: 'Current (Not Due)',
            amount: '₹${_formatIndianCurrency(bucketCurrent)}',
            invCount: '$bucketCurrentCount inv',
            isMobile: isMobile,
          ),
          _buildAgingRow(
            dotColor: const Color(0xFFF59E0B),
            label: '1-30 Days',
            amount: '₹${_formatIndianCurrency(bucket1to30)}',
            invCount: '$bucket1to30Count inv',
            isMobile: isMobile,
          ),
          _buildAgingRow(
            dotColor: const Color(0xFFEF4444),
            label: '31-60 Days',
            amount: '₹${_formatIndianCurrency(bucket31to60)}',
            invCount: '$bucket31to60Count inv',
            isMobile: isMobile,
          ),
          _buildAgingRow(
            dotColor: const Color(0xFFDC2626),
            label: '61-90 Days',
            amount: '₹${_formatIndianCurrency(bucket61to90)}',
            invCount: '$bucket61to90Count inv',
            isMobile: isMobile,
          ),
          _buildAgingRow(
            dotColor: const Color(0xFF991B1B),
            label: 'Above 90 Days',
            amount: '₹${_formatIndianCurrency(bucketAbove90)}',
            invCount: '$bucketAbove90Count inv',
            isMobile: isMobile,
          ),
          SizedBox(height: isMobile ? 12 : 18),
          // Total Receivables Purple Summary Box
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F3FF),
              borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
              border: Border.all(color: const Color(0xFFEDE9FE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TOTAL RECEIVABLES',
                  style: TextStyle(
                    fontSize: isMobile ? 9.5 : 10.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF7C3AED),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '₹${_formatIndianCurrency(_totalReceivables)}',
                    style: TextStyle(
                      fontSize: isMobile ? 20 : 24,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF5B21B6),
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                SizedBox(height: isMobile ? 6 : 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '$_pendingInvoicesCount Pending Invoices',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isMobile ? 10.5 : 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF7C3AED),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Updated: ${_rpLastUpdated.hour.toString().padLeft(2, '0')}:${_rpLastUpdated.minute.toString().padLeft(2, '0')}:${_rpLastUpdated.second.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontSize: isMobile ? 10 : 11,
                        color: const Color(0xFF6B7280),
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

    final partyTableCard = Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Title + 3 Action Buttons
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                'Party-wise Outstanding',
                style: TextStyle(
                  fontSize: isMobile ? 14 : 16,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InkWell(
                    onTap: () {
                      setState(() {
                        _showAllPartyView = true;
                      });
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 8 : 12,
                        vertical: isMobile ? 5 : 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFC7D2FE)),
                      ),
                      child: Text(
                        'VIEW ALL PARTY',
                        style: TextStyle(
                          fontSize: isMobile ? 10 : 11,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF4F46E5),
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      AppSnackbar.show(
                        context,
                        'Exporting Party Outstandings to Excel (.xlsx)...',
                        type: SnackType.success,
                      );
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 8 : 10,
                        vertical: isMobile ? 5 : 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.fileSpreadsheet,
                            size: 14,
                            color: Color(0xFF16A34A),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Excel',
                            style: TextStyle(
                              fontSize: isMobile ? 11 : 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      AppSnackbar.show(
                        context,
                        'Exporting Party Outstandings to CSV (.csv)...',
                        type: SnackType.success,
                      );
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 8 : 10,
                        vertical: isMobile ? 5 : 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.fileText,
                            size: 14,
                            color: Color(0xFF0284C7),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'CSV',
                            style: TextStyle(
                              fontSize: isMobile ? 11 : 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: isMobile ? 10 : 16),

          // Filter Controls Container (Image 4)
          Container(
            padding: EdgeInsets.all(isMobile ? 8 : 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                if (isMobile) ...[
                  // Mobile Row 1: Search field (full width)
                  Container(
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.search,
                          size: 14,
                          color: Color(0xFF94A3B8),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _rpSearchController,
                            style: const TextStyle(fontSize: 11.5),
                            decoration: const InputDecoration(
                              hintText: 'Search client/invoice...',
                              hintStyle: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF94A3B8),
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Mobile Row 2: Status dropdown + Date range picker
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _rpSelectedStatus,
                              isExpanded: true,
                              icon: const Icon(
                                LucideIcons.chevronDown,
                                size: 13,
                                color: Color(0xFF64748B),
                              ),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF334155),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'All Statuses',
                                  child: Text(
                                    'All Statuses',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'Paid',
                                  child: Text('Paid'),
                                ),
                                DropdownMenuItem(
                                  value: 'Overdue',
                                  child: Text('Overdue'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _rpSelectedStatus = val);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2030),
                              initialDateRange:
                                  _rpFromDate != null && _rpToDate != null
                                  ? DateTimeRange(
                                      start: _rpFromDate!,
                                      end: _rpToDate!,
                                    )
                                  : null,
                            );
                            if (picked != null) {
                              setState(() {
                                _rpFromDate = picked.start;
                                _rpToDate = picked.end;
                              });
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            height: 34,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _rpFromDate == null
                                        ? 'dd/mm/yyyy'
                                        : '${_rpFromDate!.day}/${_rpFromDate!.month}/${_rpFromDate!.year}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Icon(
                                    LucideIcons.calendar,
                                    size: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Text(
                                      'to',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _rpToDate == null
                                        ? 'dd/mm/yyyy'
                                        : '${_rpToDate!.day}/${_rpToDate!.month}/${_rpToDate!.year}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Icon(
                                    LucideIcons.calendar,
                                    size: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Mobile Row 3: Min ₹ & Max ₹
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 34,
                          child: TextField(
                            controller: _rpMinController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 11.5),
                            decoration: InputDecoration(
                              hintText: 'Min ₹',
                              hintStyle: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF94A3B8),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SizedBox(
                          height: 34,
                          child: TextField(
                            controller: _rpMaxController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 11.5),
                            decoration: InputDecoration(
                              hintText: 'Max ₹',
                              hintStyle: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF94A3B8),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  // Desktop Rows (Preserved completely)
                  Row(
                    children: [
                      // Search client/invoice
                      Expanded(
                        flex: 3,
                        child: Container(
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.search,
                                size: 15,
                                color: Color(0xFF94A3B8),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _rpSearchController,
                                  style: const TextStyle(fontSize: 12.5),
                                  decoration: const InputDecoration(
                                    hintText: 'Search client/invoice...',
                                    hintStyle: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF94A3B8),
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    disabledBorder: InputBorder.none,
                                    errorBorder: InputBorder.none,
                                    focusedErrorBorder: InputBorder.none,
                                    filled: false,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Status Dropdown
                      Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _rpSelectedStatus,
                            icon: const Icon(
                              LucideIcons.chevronDown,
                              size: 14,
                              color: Color(0xFF64748B),
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'All Statuses',
                                child: Text('All Statuses'),
                              ),
                              DropdownMenuItem(
                                value: 'Pending',
                                child: Text('Pending'),
                              ),
                              DropdownMenuItem(
                                value: 'Paid',
                                child: Text('Paid'),
                              ),
                              DropdownMenuItem(
                                value: 'Overdue',
                                child: Text('Overdue'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _rpSelectedStatus = val;
                                  _rpCurrentPage = 0;
                                });
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Date range picker
                      InkWell(
                        onTap: () async {
                          final picked = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2030),
                            initialDateRange:
                                _rpFromDate != null && _rpToDate != null
                                ? DateTimeRange(
                                    start: _rpFromDate!,
                                    end: _rpToDate!,
                                  )
                                : null,
                          );
                          if (picked != null) {
                            setState(() {
                              _rpFromDate = picked.start;
                              _rpToDate = picked.end;
                              _rpCurrentPage = 0;
                            });
                          }
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _rpFromDate == null
                                    ? 'dd/mm/yyyy'
                                    : '${_rpFromDate!.day}/${_rpFromDate!.month}/${_rpFromDate!.year}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                LucideIcons.calendar,
                                size: 13,
                                color: Color(0xFF64748B),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  'to',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                              ),
                              Text(
                                _rpToDate == null
                                    ? 'dd/mm/yyyy'
                                    : '${_rpToDate!.day}/${_rpToDate!.month}/${_rpToDate!.year}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                LucideIcons.calendar,
                                size: 13,
                                color: Color(0xFF64748B),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 120,
                        height: 36,
                        child: TextField(
                          controller: _rpMinController,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            hintText: 'Min ₹',
                            hintStyle: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF94A3B8),
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 120,
                        height: 36,
                        child: TextField(
                          controller: _rpMaxController,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            hintText: 'Max ₹',
                            hintStyle: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF94A3B8),
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Invoices Table: mobile card list on mobile, horizontal scroll table on desktop/macOS
          if (isMobile)
            _buildMobileInvoicesList()
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 780),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Table Header
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: isMobile ? 8 : 12,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(8),
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: isMobile ? 110 : 150,
                            child: Text(
                              'PARTY NAME',
                              style: TextStyle(
                                fontSize: isMobile ? 10 : 11,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF64748B),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: isMobile ? 85 : 120,
                            child: Text(
                              'INV NUMBER',
                              style: TextStyle(
                                fontSize: isMobile ? 10 : 11,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF64748B),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: isMobile ? 75 : 110,
                            child: Text(
                              'DUE DATE',
                              style: TextStyle(
                                fontSize: isMobile ? 10 : 11,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF64748B),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: isMobile ? 95 : 130,
                            child: Text(
                              'PENDING AMOUNT',
                              style: TextStyle(
                                fontSize: isMobile ? 10 : 11,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF64748B),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: isMobile ? 70 : 90,
                            child: Text(
                              'STATUS',
                              style: TextStyle(
                                fontSize: isMobile ? 10 : 11,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF64748B),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: isMobile ? 180 : 200,
                            child: Text(
                              'ACTIONS',
                              style: TextStyle(
                                fontSize: isMobile ? 10 : 11,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF64748B),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Table Rows
                    if (_filteredInvoices.isEmpty)
                      Container(
                        width: isMobile ? 620 : 760,
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        alignment: Alignment.center,
                        child: Column(
                          children: const [
                            Icon(
                              LucideIcons.searchX,
                              size: 32,
                              color: Color(0xFF94A3B8),
                            ),
                            SizedBox(height: 10),
                            Text(
                              'No matching invoices found.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ..._pagedInvoices.map((inv) {
                        final pendingAmt = (inv['pendingAmount'] as num)
                            .toDouble();
                        final statusLower = (inv['status'] ?? '')
                            .toString()
                            .toLowerCase();
                        final isOverdue = statusLower == 'overdue';
                        final isPendingStatus = pendingAmt > 0 && !isOverdue;

                        return Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: isMobile ? 7 : 12,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: Color(0xFFF1F5F9),
                                width: 1,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: isMobile ? 110 : 150,
                                child: Text(
                                  inv['partyName'] ?? '',
                                  style: TextStyle(
                                    fontSize: isMobile ? 11.5 : 13,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: isMobile ? 85 : 120,
                                child: Text(
                                  inv['invNumber'] ?? '',
                                  style: TextStyle(
                                    fontSize: isMobile ? 11 : 12,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: isMobile ? 75 : 110,
                                child: Text(
                                  inv['dueDate'] ?? '',
                                  style: TextStyle(
                                    fontSize: isMobile ? 11 : 12,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: isMobile ? 95 : 130,
                                child: Text(
                                  '₹${_formatIndianCurrency(pendingAmt)}',
                                  style: TextStyle(
                                    fontSize: isMobile ? 11.5 : 13,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: isMobile ? 70 : 90,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isMobile ? 6 : 8,
                                      vertical: isMobile ? 2 : 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isOverdue
                                          ? const Color(0xFFFEE2E2)
                                          : (isPendingStatus
                                                ? const Color(0xFFFEF3C7)
                                                : const Color(0xFFDCFCE7)),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      inv['status'] ?? '',
                                      style: TextStyle(
                                        fontSize: isMobile ? 9.5 : 11,
                                        fontWeight: FontWeight.bold,
                                        color: isOverdue
                                            ? const Color(0xFF991B1B)
                                            : (isPendingStatus
                                                  ? const Color(0xFF92400E)
                                                  : const Color(0xFF166534)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: isMobile ? 180 : 200,
                                child: Row(
                                  children: [
                                    IconButton(
                                      onPressed: () => _showInvoiceDetailsModal(
                                        context,
                                        inv,
                                      ),
                                      icon: Icon(
                                        LucideIcons.eye,
                                        size: isMobile ? 14 : 16,
                                        color: const Color(0xFF64748B),
                                      ),
                                      tooltip: 'View Invoice',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                    if (isOverdue || pendingAmt > 0) ...[
                                      SizedBox(width: isMobile ? 6 : 8),
                                      InkWell(
                                        onTap: () => _showRecordPaymentModal(
                                          context,
                                          inv,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                        child: Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: isMobile ? 6 : 8,
                                            vertical: isMobile ? 3 : 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEDE9FE),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFDDD6FE),
                                            ),
                                          ),
                                          child: Text(
                                            'Record\nPayment',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: isMobile ? 9 : 10,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF6D28D9),
                                              height: 1.1,
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(width: isMobile ? 6 : 8),
                                      InkWell(
                                        onTap: () {
                                          AppSnackbar.show(
                                            context,
                                            'Payment reminder sent to ${inv['partyName']} (${inv['invNumber']}) via WhatsApp & SMS',
                                            type: SnackType.success,
                                          );
                                        },
                                        borderRadius: BorderRadius.circular(6),
                                        child: Container(
                                          padding: EdgeInsets.all(
                                            isMobile ? 4 : 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFE0F2FE),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFBAE6FD),
                                            ),
                                          ),
                                          child: Icon(
                                            LucideIcons.send,
                                            size: isMobile ? 11 : 13,
                                            color: const Color(0xFF0284C7),
                                          ),
                                        ),
                                      ),
                                    ],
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
            ),
          _buildPaginationFooter(
            totalItems: _filteredInvoices.length,
            currentPage: _rpCurrentPage,
            pageSize: _rpPageSize,
            itemLabel: 'invoices',
            onPageChanged: (p) => setState(() => _rpCurrentPage = p),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        overdueBanner,
        const SizedBox(height: 16),
        miniCardsLayout,
        const SizedBox(height: 20),
        if (screenWidth >= 950)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: agingReportCard),
              const SizedBox(width: 20),
              Expanded(flex: 6, child: partyTableCard),
            ],
          )
        else
          Column(
            children: [
              agingReportCard,
              const SizedBox(height: 20),
              partyTableCard,
            ],
          ),
      ],
    );
  }

  Widget _buildCustomerOutstandingProfilesView(
    bool isMobile,
    double screenWidth,
  ) {
    // Group invoices & receivable transactions by customer name dynamically
    final Map<String, Map<String, dynamic>> profilesMap = {};
    final customers = ref.read(accountingStateProvider).customers.data;
    final Map<String, CustomerSummaryModel> customerByName = {
      for (final c in customers) c.name.trim().toLowerCase(): c,
    };

    for (final inv in _invoicesList) {
      final name = (inv['partyName'] ?? 'General Customer').toString().trim();
      if (name.isEmpty) continue;
      final cust = customerByName[name.toLowerCase()];
      final entry = profilesMap.putIfAbsent(
        name,
        () => {
          'name': name,
          'email': cust?.email.isNotEmpty == true
              ? cust!.email
              : (inv['clientEmail'] ?? '').toString(),
          'contact': cust?.phone.isNotEmpty == true
              ? cust!.phone
              : 'No Contact',
          'outstanding': 0.0,
          'paid': 0.0,
          'invoiceCount': 0,
          'dueInvoices': <Map<String, dynamic>>[],
          'payments': <Map<String, dynamic>>[],
          'lastPaymentDate': null as DateTime?,
        },
      );
      entry['invoiceCount'] = (entry['invoiceCount'] as int) + 1;
      final pending = (inv['pendingAmount'] as num?)?.toDouble() ?? 0.0;
      final paid = (inv['paidAmount'] as num?)?.toDouble() ?? 0.0;
      entry['outstanding'] = (entry['outstanding'] as double) + pending;
      entry['paid'] = (entry['paid'] as double) + paid;
      if (pending > 0) {
        (entry['dueInvoices'] as List<Map<String, dynamic>>).add(inv);
      }
      if (paid > 0) {
        (entry['payments'] as List<Map<String, dynamic>>).add({
          'date': inv['dueDate'] ?? '',
          'ref': inv['invNumber'] ?? '',
          'mode': 'Invoice Payment',
          'amount': paid,
        });
      }
    }

    for (final cust in customers) {
      final name = cust.name.trim();
      if (name.isEmpty) continue;
      profilesMap.putIfAbsent(
        name,
        () => {
          'name': name,
          'email': cust.email,
          'contact': cust.phone.isNotEmpty ? cust.phone : 'No Contact',
          'outstanding': cust.outstanding,
          'paid': 0.0,
          'invoiceCount': 0,
          'dueInvoices': <Map<String, dynamic>>[],
          'payments': <Map<String, dynamic>>[],
          'lastPaymentDate': null as DateTime?,
        },
      );
    }

    final profiles = profilesMap.values.toList();
    if (_selectedCustomerProfileName != null &&
        !profilesMap.containsKey(_selectedCustomerProfileName)) {
      _selectedCustomerProfileName = null;
    }

    final selectedProfile = _selectedCustomerProfileName != null
        ? profilesMap[_selectedCustomerProfileName]
        : null;

    final headerBar = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _showAllPartyView = false;
              _selectedCustomerProfileName = null;
            });
          },
          icon: const Icon(
            LucideIcons.arrowLeft,
            size: 14,
            color: Color(0xFF0F5B2E),
          ),
          label: const Text(
            'Back to Dashboard',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F5B2E),
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFCBD5E1)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        Text(
          'Customer Outstanding Profiles',
          style: TextStyle(
            fontSize: isMobile ? 16 : 18,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
      ],
    );

    if (profiles.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          headerBar,
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(36),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Text(
                'No customer outstanding profiles found.',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      );
    }

    final listColumn = Column(
      children: profiles.map((p) {
        final name = p['name'] as String;
        final contact = p['contact'] as String;
        final outstanding = p['outstanding'] as double;
        final invCount = p['invoiceCount'] as int;
        final isSelected = name == _selectedCustomerProfileName;
        final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () => setState(() => _selectedCustomerProfileName = name),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF6366F1)
                      : const Color(0xFFE2E8F0),
                  width: isSelected ? 1.6 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(0xFF4F46E5),
                        child: Text(
                          initial,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              contact,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'OUTSTANDING',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '₹${_formatIndianCurrency(outstanding)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'TOTAL INVOICED',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$invCount Invoices',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );

    Widget? detailCard;
    if (selectedProfile != null) {
      final sName = selectedProfile['name'] as String;
      final sEmail = (selectedProfile['email'] as String).isNotEmpty
          ? selectedProfile['email'] as String
          : 'Not Provided';
      final sContact = selectedProfile['contact'] as String;
      final sOutstanding = selectedProfile['outstanding'] as double;
      final sPaid = selectedProfile['paid'] as double;
      final lastPayDt = selectedProfile['lastPaymentDate'] as DateTime?;
      final lastPayStr = lastPayDt != null
          ? '${lastPayDt.day.toString().padLeft(2, '0')}-${lastPayDt.month.toString().padLeft(2, '0')}-${lastPayDt.year}'
          : '—';
      final dueInvoices =
          selectedProfile['dueInvoices'] as List<Map<String, dynamic>>;
      final payments =
          selectedProfile['payments'] as List<Map<String, dynamic>>;

      detailCard = Container(
        padding: EdgeInsets.all(isMobile ? 14 : 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Email: $sEmail | Contact: $sContact',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _selectedCustomerProfileName = null;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: const Color(0xFFF8FAFC),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Close Detail',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 3 Summary Cards (TOTAL OUTSTANDING, TOTAL PAID, LAST PAYMENT DATE)
            LayoutBuilder(
              builder: (context, constraints) {
                final cards = [
                  _buildRpMiniCard(
                    label: 'TOTAL OUTSTANDING',
                    value: '₹${_formatIndianCurrency(sOutstanding)}',
                    subtitle: '',
                    labelColor: const Color(0xFFDC2626),
                    valueColor: const Color(0xFFDC2626),
                    bgColor: const Color(0xFFFEF2F2),
                    borderColor: const Color(0xFFFECACA),
                    isMobile: isMobile,
                  ),
                  _buildRpMiniCard(
                    label: 'TOTAL PAID',
                    value: '₹${_formatIndianCurrency(sPaid)}',
                    subtitle: '',
                    labelColor: const Color(0xFF059669),
                    valueColor: const Color(0xFF059669),
                    bgColor: const Color(0xFFF0FDF4),
                    borderColor: const Color(0xFFBBF7D0),
                    isMobile: isMobile,
                  ),
                  _buildRpMiniCard(
                    label: 'LAST PAYMENT DATE',
                    value: lastPayStr,
                    subtitle: '',
                    labelColor: const Color(0xFF64748B),
                    valueColor: const Color(0xFF0F172A),
                    bgColor: const Color(0xFFF8FAFC),
                    borderColor: const Color(0xFFE2E8F0),
                    isMobile: isMobile,
                  ),
                ];
                if (constraints.maxWidth < 500) {
                  return Column(
                    children: [
                      cards[0],
                      const SizedBox(height: 8),
                      cards[1],
                      const SizedBox(height: 8),
                      cards[2],
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 10),
                    Expanded(child: cards[1]),
                    const SizedBox(width: 10),
                    Expanded(child: cards[2]),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),

            Text(
              'Due Invoices (${dueInvoices.length})',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Invoice',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Due Date',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Balance Due',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 1,
                    child: Text(
                      'Actions',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (dueInvoices.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                child: Text(
                  'No due invoices for this customer.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                ),
              )
            else
              ...dueInvoices.map((inv) {
                final amt = (inv['pendingAmount'] as num?)?.toDouble() ?? 0.0;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFF1F5F9)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          inv['invNumber']?.toString() ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          inv['dueDate']?.toString() ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          '₹${_formatIndianCurrency(amt)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 1,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: InkWell(
                            onTap: () => _showRecordPaymentModal(context, inv),
                            child: const Text(
                              'Pay',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6D28D9),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 18),

            const Text(
              'Payment Collection Ledger',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Date',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Ref Number',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Channel',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Amount Paid',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (payments.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                child: Text(
                  'No payment collections recorded yet.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                ),
              )
            else
              ...payments.map((tx) {
                final dtStr = (tx['date'] ?? '—').toString();
                final refStr = (tx['ref'] ?? '—').toString();
                final modeStr = (tx['mode'] ?? 'Payment').toString();
                final amtVal = (tx['amount'] as num?)?.toDouble() ?? 0.0;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFF1F5F9)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          dtStr.isNotEmpty ? dtStr : '—',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          refStr.isNotEmpty ? refStr : '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          modeStr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          '₹${_formatIndianCurrency(amtVal)}',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      );
    }

    if (detailCard == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          headerBar,
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 900
                  ? 3
                  : (constraints.maxWidth >= 560 ? 2 : 1);
              final spacing = 14.0;
              final cardWidth =
                  (constraints.maxWidth - (spacing * (cols - 1))) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: profiles.map((p) {
                  final name = p['name'] as String;
                  final contact = p['contact'] as String;
                  final outstanding = p['outstanding'] as double;
                  final invCount = p['invoiceCount'] as int;
                  final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

                  return SizedBox(
                    width: cardWidth,
                    child: InkWell(
                      onTap: () =>
                          setState(() => _selectedCustomerProfileName = name),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: const Color(0xFF4F46E5),
                                  child: Text(
                                    initial,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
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
                                        name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      Text(
                                        contact,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'OUTSTANDING',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '₹${_formatIndianCurrency(outstanding)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFDC2626),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const Text(
                                      'TOTAL INVOICED',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF94A3B8),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$invCount Invoices',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        headerBar,
        const SizedBox(height: 16),
        if (screenWidth >= 900)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: listColumn),
              const SizedBox(width: 20),
              Expanded(flex: 6, child: detailCard),
            ],
          )
        else
          Column(
            children: [listColumn, const SizedBox(height: 16), detailCard],
          ),
      ],
    );
  }

  Widget _buildMobileInvoicesList() {
    if (_filteredInvoices.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40),
        alignment: Alignment.center,
        child: Column(
          children: const [
            Icon(LucideIcons.searchX, size: 32, color: Color(0xFF94A3B8)),
            SizedBox(height: 10),
            Text(
              'No matching invoices found.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: _pagedInvoices.map((inv) {
        final pendingAmt = (inv['pendingAmount'] as num).toDouble();
        final isOverdue = inv['status'] == 'Overdue' || pendingAmt > 0;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Party name & Status
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      inv['partyName'] ?? '',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isOverdue
                          ? const Color(0xFFFEE2E2)
                          : const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      inv['status'] ?? '',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: isOverdue
                            ? const Color(0xFF991B1B)
                            : const Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Row 2: Invoice No & Due Date
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      inv['invNumber'] ?? '',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.calendar,
                          size: 11,
                          color: Color(0xFF64748B),
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            'Due: ${inv['dueDate'] ?? ''}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF64748B),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '₹${_formatIndianCurrency(pendingAmt)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 8),

              // Row 3: Action Buttons
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  InkWell(
                    onTap: () => _showInvoiceDetailsModal(context, inv),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(
                            LucideIcons.eye,
                            size: 12,
                            color: Color(0xFF64748B),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Details',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (isOverdue) ...[
                    InkWell(
                      onTap: () => _showRecordPaymentModal(context, inv),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDE9FE),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFDDD6FE)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              LucideIcons.creditCard,
                              size: 11,
                              color: Color(0xFF6D28D9),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Payment',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6D28D9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        AppSnackbar.show(
                          context,
                          'Payment reminder sent to ${inv['partyName']} (${inv['invNumber']}) via WhatsApp & SMS',
                          type: SnackType.success,
                        );
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFBAE6FD)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              LucideIcons.send,
                              size: 11,
                              color: Color(0xFF0284C7),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Remind',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRpMiniCard({
    required String label,
    required String value,
    required String subtitle,
    required Color labelColor,
    required Color valueColor,
    required Color bgColor,
    required Color borderColor,
    bool isMobile = false,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 14,
        vertical: isMobile ? 8 : 12,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isMobile ? 8.5 : 10,
              fontWeight: FontWeight.w800,
              color: labelColor,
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
                fontSize: isMobile ? 14 : 18,
                fontWeight: FontWeight.w900,
                color: valueColor,
                letterSpacing: -0.4,
              ),
            ),
          ),
          SizedBox(height: isMobile ? 2 : 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: isMobile ? 9 : 10.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgingRow({
    required Color dotColor,
    required String label,
    required String amount,
    required String invCount,
    bool isMobile = false,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isMobile ? 4 : 6),
      child: Row(
        children: [
          Container(
            width: isMobile ? 6 : 7,
            height: isMobile ? 6 : 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          SizedBox(width: isMobile ? 6 : 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: isMobile ? 11 : 12.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF334155),
              ),
            ),
          ),
          SizedBox(width: isMobile ? 6 : 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    amount,
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '($invCount)',
                    style: TextStyle(
                      fontSize: isMobile ? 9.5 : 11,
                      color: const Color(0xFF64748B),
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

  // ══════════════════════════════════════════════════════════════════════════
  // DIALOGS & ACTION HANDLERS
  // ══════════════════════════════════════════════════════════════════════════
  void _openLedgerSettingsModal(BuildContext context, String section) {
    final currentSettings = ref.read(accountingStateProvider).settings.data;
    bool autoSync = currentSettings.autoSyncInvoices;
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '$section Ledger Setup',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(LucideIcons.x, size: 18),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Manage and customize account classification heads for $section.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Auto-reconcile balance with active ledger',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Switch.adaptive(
                            value: autoSync,
                            activeColor: const Color(0xFF2563EB),
                            onChanged: (v) => setModalState(() => autoSync = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          try {
                            await ref
                                .read(accountingStateProvider.notifier)
                                .updateSettings({
                                  ...currentSettings.toUpdateJson(),
                                  'auto_sync_invoices': autoSync,
                                });
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            AppSnackbar.show(
                              context,
                              '$section settings updated successfully',
                              type: SnackType.success,
                            );
                          } catch (e) {
                            if (!context.mounted) return;
                            AppSnackbar.show(
                              context,
                              'Failed to update settings: $e',
                              type: SnackType.error,
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Save Changes',
                          style: TextStyle(fontWeight: FontWeight.bold),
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

  void _showInvoiceDetailsModal(
    BuildContext context,
    Map<String, dynamic> inv,
  ) {
    final isPaid = inv['status'] == 'Paid';
    final amt = (inv['pendingAmount'] as num).toDouble();

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 480),
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            inv['invNumber'] ?? 'Invoice Details',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Party: ${inv['partyName']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF64748B),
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
                        color: isPaid
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        inv['status'] ?? '',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isPaid
                              ? const Color(0xFF166534)
                              : const Color(0xFF991B1B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Due Date',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          Text(
                            inv['dueDate'] ?? '',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Pending Amount',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                '₹${_formatIndianCurrency(amt)}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          AppSnackbar.show(
                            context,
                            'Downloaded PDF for ${inv['invNumber']}',
                            type: SnackType.info,
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text('Download PDF'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showInvoicePaymentsHistory(BuildContext context, String invId) {
    final matching = _invoicesList
        .where((i) => i['invNumber'] == invId || i['id'] == invId)
        .toList();
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Payment Summary - $invId',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(LucideIcons.x, size: 16),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (matching.isEmpty ||
                    ((matching.first['paidAmount'] as num?)?.toDouble() ??
                            0.0) <=
                        0)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'No recorded payments found for this invoice yet.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Paid: ₹${_formatIndianCurrency((matching.first['paidAmount'] as num).toDouble())}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      'Pending: ₹${_formatIndianCurrency((matching.first['pendingAmount'] as num).toDouble())}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    trailing: Text(
                      (matching.first['status'] ?? 'Active').toString(),
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showRecordPaymentModal(BuildContext context, Map<String, dynamic> inv) {
    final amtCtrl = TextEditingController(
      text: ((inv['pendingAmount'] as num).toDouble()).toStringAsFixed(0),
    );
    final bankNames = _bankAccounts
        .map((b) => b.name.trim())
        .where((n) => n.isNotEmpty)
        .toList();
    final paymentModes = <String>{
      ...bankNames,
      'UPI / Razorpay',
      'Bank Transfer',
      'Cash in Hand',
    }.toList();
    String paymentMode = paymentModes.first;
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    if (_bankAccounts.isEmpty) {
      ref.read(accountingStateProvider.notifier).loadTabIfNeeded(4);
    }

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.all(22),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Record Payment Received',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(LucideIcons.x, size: 18),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'INVOICE DETAILS',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${inv['invNumber']} - ${inv['partyName']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'AMOUNT RECEIVED (₹)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: amtCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'PAYMENT METHOD',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: paymentMode,
                        isExpanded: true,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                        items: paymentModes
                            .map(
                              (m) => DropdownMenuItem(value: m, child: Text(m)),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => paymentMode = val);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'REFERENCE NUMBER',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: refCtrl,
                        decoration: InputDecoration(
                          hintText: 'e.g. TXN9823901',
                          hintStyle: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF94A3B8),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'NOTES',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: 'Remarks or internal notes...',
                          hintStyle: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF94A3B8),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            final invId =
                                inv['invNumber'] ?? inv['id'] ?? 'INV';
                            _showInvoicePaymentsHistory(
                              context,
                              invId.toString(),
                            );
                          },
                          icon: const Icon(
                            LucideIcons.history,
                            size: 14,
                            color: Color(0xFF2563EB),
                          ),
                          label: const Text(
                            'View Payment History',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                final paidAmount =
                                    double.tryParse(amtCtrl.text.trim()) ?? 0.0;
                                if (paidAmount <= 0) {
                                  AppSnackbar.show(
                                    context,
                                    'Please enter a valid payment amount',
                                    type: SnackType.warning,
                                  );
                                  return;
                                }

                                try {
                                  final invId =
                                      (inv['id'] ?? inv['invNumber'] ?? '')
                                          .toString();
                                  final combinedNotes = [
                                    if (refCtrl.text.trim().isNotEmpty)
                                      'Ref: ${refCtrl.text.trim()}',
                                    if (notesCtrl.text.trim().isNotEmpty)
                                      notesCtrl.text.trim(),
                                  ].join(' | ');
                                  await ref
                                      .read(accountingStateProvider.notifier)
                                      .recordInvoicePayment(
                                        invoiceId: invId,
                                        amount: paidAmount,
                                        mode: paymentMode,
                                        notes: combinedNotes.isNotEmpty
                                            ? combinedNotes
                                            : 'Invoice payment recorded from Accounting',
                                      );
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  AppSnackbar.show(
                                    context,
                                    'Payment of ₹${_formatIndianCurrency(paidAmount)} recorded for ${inv['partyName']}',
                                    type: SnackType.success,
                                  );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  AppSnackbar.show(
                                    context,
                                    'Failed to record invoice payment: $e',
                                    type: SnackType.error,
                                  );
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF6D28D9),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text(
                                'Save Collection',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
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

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 3: EXPENSES
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildExpensesTab(bool isMobile) {
    final s = ref.read(accountingStateProvider);
    final expState = s.expenses;

    final List<Map<String, dynamic>> rows = [];
    for (final e in expState.data) {
      rows.add({
        'category': e.category,
        'description': e.description.isNotEmpty ? e.description : e.category,
        'date': e.date.isNotEmpty ? e.date : '—',
        'status': e.status.isNotEmpty ? e.status : 'Completed',
        'amount': e.amount,
      });
    }

    double totalMtd = 0.0;
    double operatingCosts = 0.0;
    double payablesBalance = s.balanceSheet.data.accountsPayable;
    if (payablesBalance == 0.0 && s.payables.data.isNotEmpty) {
      payablesBalance = s.payables.data.fold<double>(
        0.0,
        (sum, p) => sum + p.outstandingAmount,
      );
    }
    final Map<String, double> catTotals = {};

    for (final r in rows) {
      final amt = (r['amount'] as num).toDouble();
      final cat = r['category'].toString();
      final status = r['status'].toString().toLowerCase();
      totalMtd += amt;
      if (!cat.toLowerCase().contains('purchase') && status != 'pending') {
        operatingCosts += amt;
      }
      catTotals[cat] = (catTotals[cat] ?? 0.0) + amt;
    }

    String topCategory = '—';
    double topCatVal = -1;
    catTotals.forEach((k, v) {
      if (v > topCatVal) {
        topCatVal = v;
        topCategory = k;
      }
    });

    final summaryCards = [
      _buildExpenseSummaryKpiCard(
        title: 'TOTAL MTD',
        value: '₹${_formatIndianCurrency(totalMtd)}',
        icon: LucideIcons.trendingDown,
        iconBg: const Color(0xFFFFF1F2),
        iconColor: const Color(0xFFE11D48),
      ),
      _buildExpenseSummaryKpiCard(
        title: 'OPERATING COSTS',
        value: '₹${_formatIndianCurrency(operatingCosts)}',
        icon: LucideIcons.layers,
        iconBg: const Color(0xFFECFDF5),
        iconColor: const Color(0xFF059669),
      ),
      _buildExpenseSummaryKpiCard(
        title: 'TOP EXPENSE CAT.',
        value: topCategory,
        icon: LucideIcons.building2,
        iconBg: const Color(0xFFEEF2FF),
        iconColor: const Color(0xFF6366F1),
      ),
      _buildExpenseSummaryKpiCard(
        title: 'PAYABLES BALANCE',
        value: '₹${_formatIndianCurrency(payablesBalance)}',
        icon: LucideIcons.wallet,
        iconBg: const Color(0xFFFFF7ED),
        iconColor: const Color(0xFFD97706),
      ),
    ];

    final kpiRow = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 760) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: summaryCards[0]),
                  const SizedBox(width: 10),
                  Expanded(child: summaryCards[1]),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: summaryCards[2]),
                  const SizedBox(width: 10),
                  Expanded(child: summaryCards[3]),
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: summaryCards[0]),
            const SizedBox(width: 12),
            Expanded(child: summaryCards[1]),
            const SizedBox(width: 12),
            Expanded(child: summaryCards[2]),
            const SizedBox(width: 12),
            Expanded(child: summaryCards[3]),
          ],
        );
      },
    );

    final tableCard = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: isMobile
          ? Column(
              children: rows.isEmpty
                  ? const [
                      Padding(
                        padding: EdgeInsets.all(28),
                        child: Text(
                          'No expense entries logged yet.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ]
                  : rows.map((r) {
                      final status = r['status'].toString();
                      final statusColor = status.toLowerCase() == 'paid'
                          ? const Color(0xFF059669)
                          : (status.toLowerCase() == 'pending'
                                ? const Color(0xFFD97706)
                                : const Color(0xFF475569));
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFF1F5F9)),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEEF2FF),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    r['category'].toString(),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF4F46E5),
                                    ),
                                  ),
                                ),
                                Text(
                                  '₹${_formatIndianCurrency((r['amount'] as num).toDouble())}',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFDC2626),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              r['description'].toString(),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  r['date'].toString(),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                Text(
                                  status,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList(),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final tableWidth = math.max(constraints.maxWidth, 680.0);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 13,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF8FAFC),
                            border: Border(
                              bottom: BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                flex: 22,
                                child: Text(
                                  'EXPENSE CATEGORY',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 32,
                                child: Text(
                                  'DESCRIPTION',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 16,
                                child: Text(
                                  'DATE',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 14,
                                child: Text(
                                  'STATUS',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 16,
                                child: Text(
                                  'AMOUNT',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (rows.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Text(
                              'No expense entries logged yet.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          )
                        else
                          ...rows.map((r) {
                            final status = r['status'].toString();
                            final statusColor = status.toLowerCase() == 'paid'
                                ? const Color(0xFF059669)
                                : (status.toLowerCase() == 'pending'
                                      ? const Color(0xFFD97706)
                                      : const Color(0xFF475569));
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 13,
                              ),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Color(0xFFF1F5F9)),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 22,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEEF2FF),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          r['category'].toString(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF4F46E5),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 32,
                                    child: Text(
                                      r['description'].toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 16,
                                    child: Text(
                                      r['date'].toString(),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 14,
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: statusColor,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 16,
                                    child: Text(
                                      '₹${_formatIndianCurrency((r['amount'] as num).toDouble())}',
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFDC2626),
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
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [kpiRow, const SizedBox(height: 16), tableCard],
    );
  }

  Widget _buildExpenseSummaryKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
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
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
        ],
      ),
    );
  }

  Widget _buildBentoSectionCard({
    required String title,
    required String total,
    required Color accentColor,
    required List<Map<String, dynamic>> items,
    bool isMobile = false,
  }) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 3),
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
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isMobile ? 13.5 : 15,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    total,
                    style: TextStyle(
                      fontSize: isMobile ? 14.5 : 16,
                      fontWeight: FontWeight.w900,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 10 : 16),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          SizedBox(height: isMobile ? 8 : 12),
          ...items.map((item) {
            final double pct = (item['pct'] as num).toDouble();
            return Padding(
              padding: EdgeInsets.symmetric(vertical: isMobile ? 5 : 8),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item['label'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: isMobile ? 11.5 : 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF334155),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            item['value'],
                            style: TextStyle(
                              fontSize: isMobile ? 11.5 : 12.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct,
                      backgroundColor: const Color(0xFFF1F5F9),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        accentColor.withValues(alpha: 0.7),
                      ),
                      minHeight: isMobile ? 4 : 5,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // MODALS & ACTIONS (ALL FUNCTIONAL)
  // ══════════════════════════════════════════════════════════════════════════

  // 1. RECORD ENTRY MODAL
  void _openRecordEntryModal(BuildContext context) {
    String entryType = 'Income / Sales';
    DateTime selectedDate = DateTime.now();
    final customerNameCtrl = TextEditingController();
    final customerFocusNode = FocusNode();
    bool showCustomerDropdown = false;
    String category = 'Sales Revenue';
    String paymentMode = 'Cash in Hand';
    final amountCtrl = TextEditingController(text: '0.00');
    final notesCtrl = TextEditingController();

    final initialState = ref.read(accountingStateProvider);
    if (!initialState.customers.isLoaded && !initialState.customers.isLoading) {
      ref.read(accountingStateProvider.notifier).refreshCustomers();
    }
    if (!initialState.bankAccounts.isLoaded &&
        !initialState.bankAccounts.isLoading) {
      ref.read(accountingStateProvider.notifier).loadTabIfNeeded(4);
    }

    List<String> categoriesForType(String type) {
      if (type == 'Income / Sales') {
        return const ['Sales Revenue', 'Other Income'];
      }
      if (type == 'Expense') {
        return const [
          'Rent & Utilities',
          'Salary & Wages',
          'Office Expenses',
          'Utilities',
          'Marketing',
          'Raw Materials',
          'Consulting',
          'Other',
        ];
      }
      return const ['Contra', 'Adjustment', 'Other'];
    }

    showDialog(
      context: context,
      builder: (ctx) {
        return Consumer(
          builder: (consumerCtx, modalRef, _) {
            final accState = modalRef.watch(accountingStateProvider);
            final registeredCustomers = accState.aggregatedCustomers;
            final bankModes = accState.bankAccounts.data
                .map((b) => b.bankName.trim())
                .where((n) => n.isNotEmpty)
                .toList();
            final availableModes = <String>{
              ...bankModes,
              'Cash in Hand',
              'UPI / Razorpay',
              'Bank Transfer',
            }.toList();
            if (!availableModes.contains(paymentMode)) {
              paymentMode = availableModes.first;
            }
            return StatefulBuilder(
              builder: (dialogCtx, setModalState) {
                final screenWidth = MediaQuery.of(dialogCtx).size.width;
                final isMobile = screenWidth < 500;

                Widget buildLabel(String text) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      text,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  );
                }

                final dateStr =
                    '${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}';

                return Dialog(
                  backgroundColor: Colors.white,
                  insetPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 24,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Container(
                    width: 520,
                    constraints: const BoxConstraints(maxWidth: 520),
                    padding: const EdgeInsets.all(24),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header Row: Title + Circular 'X' close button
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'New Financial Entry',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                  letterSpacing: -0.3,
                                ),
                              ),
                              InkWell(
                                onTap: () => Navigator.pop(ctx),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFF1F5F9),
                                    shape: BoxShape.circle,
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
                          const SizedBox(height: 20),

                          // Row 1: Entry Type & Date
                          if (!isMobile)
                            Row(
                              children: [
                                // Entry Type
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      buildLabel('Entry Type'),
                                      DropdownButtonFormField<String>(
                                        value: entryType,
                                        isExpanded: true,
                                        decoration: InputDecoration(
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 12,
                                              ),
                                        ),
                                        items: const [
                                          DropdownMenuItem(
                                            value: 'Income / Sales',
                                            child: Text('Income / Sales'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'Expense',
                                            child: Text('Expense'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'Transfer',
                                            child: Text('Transfer'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'Journal Entry',
                                            child: Text('Journal Entry'),
                                          ),
                                        ],
                                        onChanged: (val) {
                                          if (val != null) {
                                            setModalState(() {
                                              entryType = val;
                                              final validCats =
                                                  categoriesForType(val);
                                              if (!validCats.contains(
                                                category,
                                              )) {
                                                category = validCats.first;
                                              }
                                            });
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                // Date
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      buildLabel('Date'),
                                      InkWell(
                                        onTap: () async {
                                          final picked = await showDatePicker(
                                            context: dialogCtx,
                                            initialDate: selectedDate,
                                            firstDate: DateTime(2020),
                                            lastDate: DateTime(2035),
                                          );
                                          if (picked != null) {
                                            setModalState(
                                              () => selectedDate = picked,
                                            );
                                          }
                                        },
                                        child: Container(
                                          height: 48,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                dateStr,
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  color: Color(0xFF0F172A),
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              const Icon(
                                                LucideIcons.calendar,
                                                size: 16,
                                                color: Color(0xFF334155),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            buildLabel('Entry Type'),
                            DropdownButtonFormField<String>(
                              value: entryType,
                              decoration: InputDecoration(
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Income / Sales',
                                  child: Text('Income / Sales'),
                                ),
                                DropdownMenuItem(
                                  value: 'Expense',
                                  child: Text('Expense'),
                                ),
                                DropdownMenuItem(
                                  value: 'Transfer',
                                  child: Text('Transfer'),
                                ),
                                DropdownMenuItem(
                                  value: 'Journal Entry',
                                  child: Text('Journal Entry'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setModalState(() {
                                    entryType = val;
                                    final validCats = categoriesForType(val);
                                    if (!validCats.contains(category)) {
                                      category = validCats.first;
                                    }
                                  });
                                }
                              },
                            ),
                            const SizedBox(height: 14),
                            buildLabel('Date'),
                            InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: dialogCtx,
                                  initialDate: selectedDate,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (picked != null) {
                                  setModalState(() => selectedDate = picked);
                                }
                              },
                              child: Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      dateStr,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const Icon(
                                      LucideIcons.calendar,
                                      size: 16,
                                      color: Color(0xFF334155),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),

                          // Row 2: Customer Name
                          Builder(
                            builder: (_) {
                              final q = customerNameCtrl.text
                                  .trim()
                                  .toLowerCase();
                              final filteredCustomers = q.isEmpty
                                  ? registeredCustomers
                                  : registeredCustomers
                                        .where(
                                          (c) =>
                                              c.name.toLowerCase().contains(
                                                q,
                                              ) ||
                                              c.phone.toLowerCase().contains(q),
                                        )
                                        .toList();
                              final isCustLoading =
                                  accState.customers.isLoading;
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'Customer Name',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF334155),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (isCustLoading)
                                                const Padding(
                                                  padding: EdgeInsets.only(
                                                    right: 6,
                                                  ),
                                                  child: SizedBox(
                                                    width: 10,
                                                    height: 10,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 1.8,
                                                          color: Color(
                                                            0xFF059669,
                                                          ),
                                                        ),
                                                  ),
                                                ),
                                              Flexible(
                                                child: Text(
                                                  '${registeredCustomers.length} registered customers available',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF059669),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextField(
                                    controller: customerNameCtrl,
                                    focusNode: customerFocusNode,
                                    onTap: () {
                                      if (!showCustomerDropdown) {
                                        setModalState(
                                          () => showCustomerDropdown = true,
                                        );
                                      }
                                    },
                                    onChanged: (_) {
                                      setModalState(
                                        () => showCustomerDropdown = true,
                                      );
                                    },
                                    decoration: InputDecoration(
                                      hintText:
                                          'Search or enter customer name...',
                                      hintStyle: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF94A3B8),
                                      ),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          showCustomerDropdown
                                              ? LucideIcons.chevronUp
                                              : LucideIcons.chevronDown,
                                          size: 16,
                                          color: const Color(0xFF64748B),
                                        ),
                                        onPressed: () {
                                          setModalState(
                                            () => showCustomerDropdown =
                                                !showCustomerDropdown,
                                          );
                                        },
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                          color: Color(0xFFE2E8F0),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: showCustomerDropdown
                                              ? const Color(0xFF2563EB)
                                              : const Color(0xFFE2E8F0),
                                          width: showCustomerDropdown
                                              ? 1.5
                                              : 1.0,
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF2563EB),
                                          width: 1.5,
                                        ),
                                      ),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                    ),
                                  ),
                                  if (showCustomerDropdown) ...[
                                    const SizedBox(height: 4),
                                    Container(
                                      constraints: const BoxConstraints(
                                        maxHeight: 220,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: const Color(0xFFE2E8F0),
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x14000000),
                                            blurRadius: 12,
                                            offset: Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child:
                                          accState.customers.hasError &&
                                              registeredCustomers.isEmpty
                                          ? Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      accState
                                                              .customers
                                                              .error ??
                                                          'Unable to load customers',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        color: Color(
                                                          0xFFDC2626,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  TextButton(
                                                    onPressed: () => modalRef
                                                        .read(
                                                          accountingStateProvider
                                                              .notifier,
                                                        )
                                                        .refreshCustomers(),
                                                    child: const Text('Retry'),
                                                  ),
                                                ],
                                              ),
                                            )
                                          : filteredCustomers.isEmpty
                                          ? Padding(
                                              padding: const EdgeInsets.all(14),
                                              child: Text(
                                                isCustLoading
                                                    ? 'Loading registered customers...'
                                                    : 'No matching customers found.',
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color: Color(0xFF64748B),
                                                ),
                                              ),
                                            )
                                          : ListView.separated(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 4,
                                                  ),
                                              shrinkWrap: true,
                                              itemCount:
                                                  filteredCustomers.length,
                                              separatorBuilder: (_, _) =>
                                                  const Divider(
                                                    height: 1,
                                                    color: Color(0xFFF1F5F9),
                                                  ),
                                              itemBuilder: (ctx, idx) {
                                                final c =
                                                    filteredCustomers[idx];
                                                return InkWell(
                                                  onTap: () {
                                                    setModalState(() {
                                                      customerNameCtrl.text =
                                                          c.name;
                                                      showCustomerDropdown =
                                                          false;
                                                    });
                                                    customerFocusNode.unfocus();
                                                  },
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 14,
                                                          vertical: 10,
                                                        ),
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                c.name,
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style: const TextStyle(
                                                                  fontSize: 13,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: Color(
                                                                    0xFF0F172A,
                                                                  ),
                                                                ),
                                                              ),
                                                              if (c.phone
                                                                  .trim()
                                                                  .isNotEmpty) ...[
                                                                const SizedBox(
                                                                  height: 2,
                                                                ),
                                                                Text(
                                                                  'Phone: ${c.phone.trim()}',
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                    color: Color(
                                                                      0xFF64748B,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ],
                                                          ),
                                                        ),
                                                        if (c.outstanding >
                                                            0) ...[
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Container(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal: 8,
                                                                  vertical: 3,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color:
                                                                  const Color(
                                                                    0xFFFEE2E2,
                                                                  ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    6,
                                                                  ),
                                                            ),
                                                            child: Text(
                                                              'Due: ₹${_formatIndianCurrency(c.outstanding)}',
                                                              style: const TextStyle(
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: Color(
                                                                  0xFFDC2626,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 14),

                          // Row 3: Category & Payment Mode
                          if (!isMobile)
                            Row(
                              children: [
                                // Category
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      buildLabel('Category'),
                                      DropdownButtonFormField<String>(
                                        value: category,
                                        isExpanded: true,
                                        decoration: InputDecoration(
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 12,
                                              ),
                                        ),
                                        items: categoriesForType(entryType)
                                            .map(
                                              (c) => DropdownMenuItem(
                                                value: c,
                                                child: Text(c),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (val) {
                                          if (val != null) {
                                            setModalState(() => category = val);
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                // Payment Mode
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      buildLabel('Payment Mode'),
                                      DropdownButtonFormField<String>(
                                        value: paymentMode,
                                        isExpanded: true,
                                        decoration: InputDecoration(
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 12,
                                              ),
                                        ),
                                        items: availableModes
                                            .map(
                                              (m) => DropdownMenuItem(
                                                value: m,
                                                child: Text(m),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (val) {
                                          if (val != null) {
                                            setModalState(
                                              () => paymentMode = val,
                                            );
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            buildLabel('Category'),
                            DropdownButtonFormField<String>(
                              value: category,
                              isExpanded: true,
                              decoration: InputDecoration(
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                              items: categoriesForType(entryType)
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(c),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setModalState(() => category = val);
                                }
                              },
                            ),
                            const SizedBox(height: 14),
                            buildLabel('Payment Mode'),
                            DropdownButtonFormField<String>(
                              value: paymentMode,
                              isExpanded: true,
                              decoration: InputDecoration(
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                              items: availableModes
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(m),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setModalState(() => paymentMode = val);
                                }
                              },
                            ),
                          ],
                          const SizedBox(height: 14),

                          // Row 4: Amount (₹)
                          buildLabel('Amount (₹)'),
                          TextField(
                            controller: amountCtrl,
                            textAlign: TextAlign.center,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                            decoration: InputDecoration(
                              hintText: '0.00',
                              hintStyle: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF94A3B8),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0),
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Row 5: Notes / Reference
                          buildLabel('Notes / Reference'),
                          TextField(
                            controller: notesCtrl,
                            decoration: InputDecoration(
                              hintText: 'e.g. Inv #123 or Bill Reference',
                              hintStyle: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF94A3B8),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0),
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),

                          // Row 6: Save Financial Entry Button
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: () async {
                                final rawAmt = amountCtrl.text
                                    .replaceAll(',', '')
                                    .trim();
                                final amt = double.tryParse(rawAmt) ?? 0.0;
                                if (amt <= 0) {
                                  AppSnackbar.show(
                                    context,
                                    'Please enter a valid amount greater than 0',
                                    type: SnackType.warning,
                                  );
                                  return;
                                }

                                final isExpense = entryType == 'Expense';
                                final dateFormatted =
                                    '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}';
                                final custName = customerNameCtrl.text.trim();
                                final combinedNotes = [
                                  if (custName.isNotEmpty)
                                    'Customer: $custName',
                                  if (notesCtrl.text.trim().isNotEmpty)
                                    notesCtrl.text.trim(),
                                ].join(' | ');

                                try {
                                  await ref
                                      .read(accountingStateProvider.notifier)
                                      .createLedgerEntry(
                                        entryType: isExpense
                                            ? 'expense'
                                            : 'income',
                                        date: dateFormatted,
                                        amount: amt,
                                        category: category,
                                        mode: paymentMode,
                                        notes: combinedNotes,
                                        status: 'Completed',
                                      );
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  AppSnackbar.show(
                                    context,
                                    'Financial entry saved successfully!',
                                    type: SnackType.success,
                                  );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  AppSnackbar.show(
                                    context,
                                    'Failed to save entry: $e',
                                    type: SnackType.error,
                                  );
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(
                                  0xFF6D28D9,
                                ), // Vibrant purple matching screenshot
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'Save Financial Entry',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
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
      },
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 2. ADD NEW BANK MODAL (EXACT MATCH TO SCREENSHOT)
  // ══════════════════════════════════════════════════════════════════════════
  Future<void> _openAddBankModal(
    BuildContext context, {
    _BankAccountData? existingBank,
  }) async {
    if (existingBank == null && !await confirmSubscriptionQuota(
      context, ref, BusinessQuota.bankAccounts,
      count: (_) async => (await ref.read(accountingRepositoryProvider).getBankAccounts(
        accountEmail: ref.read(currentSubscriptionScopeProvider).$1,
        branchId: allShowroomsForSubscriptionUsage,
      )).length,
    )) {
      return;
    }
    if (!context.mounted) return;
    final isEdit = existingBank != null;
    final bankNameCtrl = TextEditingController(
      text: existingBank?.holder ?? '',
    );
    final accountNameCtrl = TextEditingController(
      text: existingBank?.name ?? '',
    );
    final accountNumCtrl = TextEditingController(
      text: existingBank?.accountNumber ?? '',
    );
    final ifscCtrl = TextEditingController(text: existingBank?.ifsc ?? '');
    final branchCtrl = TextEditingController(text: existingBank?.branch ?? '');
    final openingBalCtrl = TextEditingController(
      text: existingBank != null ? existingBank.balance.toStringAsFixed(2) : '',
    );

    String selectedAccountType = existingBank?.accountType ?? 'Savings';
    if (!const [
      'Savings',
      'Current',
      'Overdraft',
      'Cash Credit',
    ].contains(selectedAccountType)) {
      selectedAccountType = 'Savings';
    }
    String selectedStatus = existingBank?.status ?? 'Active';
    if (!const ['Active', 'Inactive'].contains(selectedStatus)) {
      selectedStatus = 'Active';
    }

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final mediaQuery = MediaQuery.of(context);
            final dialogWidth = mediaQuery.size.width;
            final isSmall = dialogWidth < 540;

            Widget buildFieldLabel(String label) {
              return Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              );
            }

            Widget buildTextInput({
              required TextEditingController controller,
              required String hint,
              TextInputType keyboardType = TextInputType.text,
            }) {
              return SizedBox(
                height: 42,
                child: TextField(
                  controller: controller,
                  keyboardType: keyboardType,
                  onChanged: (_) => setDialogState(() {}),
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF94A3B8),
                      fontWeight: FontWeight.normal,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                        color: Color(0xFF2563EB),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              );
            }

            Widget buildDropdown<T>({
              required T value,
              required List<T> items,
              required ValueChanged<T?> onChanged,
            }) {
              return Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<T>(
                    value: value,
                    isExpanded: true,
                    icon: const Icon(
                      LucideIcons.chevronDown,
                      size: 16,
                      color: Color(0xFF64748B),
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.w500,
                    ),
                    items: items.map((T item) {
                      return DropdownMenuItem<T>(
                        value: item,
                        child: Text(item.toString()),
                      );
                    }).toList(),
                    onChanged: onChanged,
                  ),
                ),
              );
            }

            Widget buildRow(Widget left, Widget right) {
              if (isSmall) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [left, const SizedBox(height: 14), right],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 16),
                  Expanded(child: right),
                ],
              );
            }

            final hasValues =
                bankNameCtrl.text.trim().isNotEmpty &&
                accountNumCtrl.text.trim().isNotEmpty;

            return Dialog(
              backgroundColor: Colors.white,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 540),
                padding: const EdgeInsets.all(28),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              isEdit
                                  ? 'Edit Bank Account'
                                  : 'Add New Bank Account',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => Navigator.pop(ctx),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: const Center(
                                child: Icon(
                                  LucideIcons.x,
                                  size: 16,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),

                      // Row 1: Bank Name * | Account Name *
                      buildRow(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildFieldLabel('Bank Name *'),
                            const SizedBox(height: 6),
                            buildTextInput(
                              controller: bankNameCtrl,
                              hint: 'e.g. HDFC Bank',
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildFieldLabel('Account Name *'),
                            const SizedBox(height: 6),
                            buildTextInput(
                              controller: accountNameCtrl,
                              hint: 'e.g. Main Business Savings',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Row 2: Account Number * | IFSC Code *
                      buildRow(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildFieldLabel('Account Number *'),
                            const SizedBox(height: 6),
                            buildTextInput(
                              controller: accountNumCtrl,
                              hint: 'e.g. 501002938128',
                              keyboardType: TextInputType.number,
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildFieldLabel('IFSC Code *'),
                            const SizedBox(height: 6),
                            buildTextInput(
                              controller: ifscCtrl,
                              hint: 'E.G. HDFC0000001',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Row 3: Branch Name (Optional) | Opening Balance (₹) *
                      buildRow(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildFieldLabel('Branch Name (Optional)'),
                            const SizedBox(height: 6),
                            buildTextInput(
                              controller: branchCtrl,
                              hint: 'e.g. Bandra East',
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildFieldLabel('Opening Balance (₹) *'),
                            const SizedBox(height: 6),
                            buildTextInput(
                              controller: openingBalCtrl,
                              hint: '0.00',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Row 4: Account Type | Status
                      buildRow(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildFieldLabel('Account Type'),
                            const SizedBox(height: 6),
                            buildDropdown<String>(
                              value: selectedAccountType,
                              items: const [
                                'Savings',
                                'Current',
                                'Overdraft',
                                'Cash Credit',
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setDialogState(
                                    () => selectedAccountType = val,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildFieldLabel('Status'),
                            const SizedBox(height: 6),
                            buildDropdown<String>(
                              value: selectedStatus,
                              items: const ['Active', 'Inactive'],
                              onChanged: (val) {
                                if (val != null) {
                                  setDialogState(() => selectedStatus = val);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Save Bank Account Button
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton(
                          onPressed: () async {
                            final bName = bankNameCtrl.text.trim();
                            final accName = accountNameCtrl.text.trim();
                            final accNum = accountNumCtrl.text.trim();
                            final ifsc = ifscCtrl.text.trim();
                            final branch = branchCtrl.text.trim();
                            final bal =
                                double.tryParse(openingBalCtrl.text.trim()) ??
                                0.0;

                            if (bName.isEmpty &&
                                accNum.isEmpty &&
                                accName.isEmpty) {
                              AppSnackbar.show(
                                context,
                                'Please enter bank details before saving',
                                type: SnackType.warning,
                              );
                              return;
                            }

                            final effectiveHolder = bName.isNotEmpty
                                ? bName
                                : 'Bank Account';
                            final effectiveName = accName.isNotEmpty
                                ? accName
                                : (bName.isNotEmpty ? bName : 'Account');

                            try {
                              final notifier = ref.read(
                                accountingStateProvider.notifier,
                              );
                              if (isEdit) {
                                await notifier.updateBankAccount(
                                  accountId: existingBank.id,
                                  payload: {
                                    'bank_name': effectiveName,
                                    'account_holder': effectiveHolder,
                                    'account_number': accNum,
                                    'ifsc': ifsc,
                                    'branch': branch,
                                    'current_balance': bal,
                                    'account_type': selectedAccountType,
                                    'status': selectedStatus,
                                  },
                                );
                              } else {
                                await notifier.createBankAccount(
                                  bankName: effectiveName,
                                  accountHolder: effectiveHolder,
                                  accountNumber: accNum,
                                  ifsc: ifsc,
                                  branch: branch,
                                  currentBalance: bal,
                                );
                              }
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              AppSnackbar.show(
                                context,
                                isEdit
                                    ? 'Bank account updated successfully'
                                    : 'Bank account added successfully',
                                type: SnackType.success,
                              );
                            } on SubscriptionLimitException catch (e) {
                              if (context.mounted) await showSubscriptionLimit(context, e);
                            } catch (e) {
                              if (!context.mounted) return;
                              AppSnackbar.show(
                                context,
                                isEdit
                                    ? 'Failed to update bank account: $e'
                                    : 'Failed to create bank account: $e',
                                type: SnackType.error,
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hasValues
                                ? const Color(0xFF2563EB)
                                : const Color(0xFFD6DFE8),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            isEdit ? 'Save Changes' : 'Save Bank Account',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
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

  // ══════════════════════════════════════════════════════════════════════════
  // 3. BANK HISTORY MODAL
  // ══════════════════════════════════════════════════════════════════════════
  void _openBankHistoryModal(BuildContext context, _BankAccountData bank) {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 620),
            padding: EdgeInsets.all(
              MediaQuery.of(ctx).size.width < 500 ? 16 : 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                LucideIcons.landmark,
                                color: Color(0xFF2563EB),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${bank.name} - Statement',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    '${bank.holder}${bank.accountNumber != null && bank.accountNumber!.isNotEmpty ? ' • A/C: ${bank.accountNumber}' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          LucideIcons.x,
                          size: 20,
                          color: Color(0xFF64748B),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Color(0xFFF1F5F9)),
                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 280;
                        if (isNarrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'CURRENT BALANCE',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '₹${_formatNumber(bank.balance)}',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF2563EB),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    AppSnackbar.show(
                                      context,
                                      'Exported Bank Statement PDF for ${bank.name}',
                                      type: SnackType.success,
                                    );
                                  },
                                  icon: const Icon(
                                    LucideIcons.fileDown,
                                    size: 14,
                                  ),
                                  label: const Text(
                                    'Export Statement',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                      color: Color(0xFFE2E8F0),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'CURRENT BALANCE',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '₹${_formatNumber(bank.balance)}',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF2563EB),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: () {
                                AppSnackbar.show(
                                  context,
                                  'Exported Bank Statement PDF for ${bank.name}',
                                  type: SnackType.success,
                                );
                              },
                              icon: const Icon(LucideIcons.fileDown, size: 14),
                              label: const Text(
                                'Export Statement',
                                style: TextStyle(fontSize: 11),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                  color: Color(0xFFE2E8F0),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openBankTxModal(context, bank, isDeposit: true);
                        },
                        icon: const Icon(
                          LucideIcons.arrowDownLeft,
                          size: 14,
                          color: Color(0xFF16A34A),
                        ),
                        label: const Text(
                          'Deposit',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openBankTxModal(context, bank, isDeposit: false);
                        },
                        icon: const Icon(
                          LucideIcons.arrowUpRight,
                          size: 14,
                          color: Color(0xFFDC2626),
                        ),
                        label: const Text(
                          'Withdraw',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      if (_bankAccounts.length > 1)
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openBankTransferModal(context, bank);
                          },
                          icon: const Icon(
                            LucideIcons.arrowLeftRight,
                            size: 14,
                            color: Color(0xFF2563EB),
                          ),
                          label: const Text(
                            'Transfer',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openAddBankModal(context, existingBank: bank);
                        },
                        icon: const Icon(
                          LucideIcons.pencil,
                          size: 14,
                          color: Color(0xFF475569),
                        ),
                        label: const Text(
                          'Edit',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (dCtx) => AlertDialog(
                              title: const Text('Delete Bank Account?'),
                              content: Text(
                                'Delete ${bank.name}? This cannot be undone.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dCtx, false),
                                  child: const Text('Cancel'),
                                ),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(dCtx, true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFDC2626),
                                  ),
                                  child: const Text(
                                    'Delete',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          );
                          if (confirm != true) return;
                          try {
                            await ref
                                .read(accountingStateProvider.notifier)
                                .deleteBankAccount(bank.id);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppSnackbar.show(
                                context,
                                'Bank account deleted',
                                type: SnackType.success,
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              AppSnackbar.show(
                                context,
                                'Delete failed: $e',
                                type: SnackType.error,
                              );
                            }
                          }
                        },
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 14,
                          color: Color(0xFFDC2626),
                        ),
                        label: const Text(
                          'Delete',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'Recent Entries',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Aligned Table for bank entries (mobile card on mobile, table on desktop/macOS)
                  Builder(
                    builder: (context) {
                      final isMobile =
                          (Theme.of(context).platform != TargetPlatform.macOS &&
                              Theme.of(context).platform !=
                                  TargetPlatform.windows &&
                              Theme.of(context).platform !=
                                  TargetPlatform.linux) &&
                          MediaQuery.of(context).size.width < 950;
                      if (isMobile) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x06000000),
                                blurRadius: 4,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      bank.balance > 0
                                          ? 'Opening Balance'
                                          : 'Account Created',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDCFCE7),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'CREDIT',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF16A34A),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(
                                    LucideIcons.calendar,
                                    size: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    '14 Oct 2026',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '₹${_formatNumber(bank.balance)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F5F9),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Running Balance',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '₹${_formatNumber(bank.balance)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }
                      return Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              headingRowHeight: 38,
                              dataRowMinHeight: 40,
                              dataRowMaxHeight: 44,
                              headingRowColor: WidgetStateProperty.all(
                                const Color(0xFFF8FAFC),
                              ),
                              columns: const [
                                DataColumn(
                                  label: Text(
                                    'Date',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Description',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Type',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  numeric: true,
                                  label: Text(
                                    'Amount',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  numeric: true,
                                  label: Text(
                                    'Balance',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ],
                              rows: [
                                DataRow(
                                  cells: [
                                    const DataCell(
                                      Text(
                                        '14 Oct 2026',
                                        style: TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        bank.balance > 0
                                            ? 'Opening Balance'
                                            : 'Account Created',
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                    const DataCell(
                                      Text(
                                        'CREDIT',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF16A34A),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        '₹${_formatNumber(bank.balance)}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF16A34A),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        '₹${_formatNumber(bank.balance)}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0F172A),
                                        ),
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
                  ),
                  const SizedBox(height: 20),

                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Close',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // 4. GST VIEW DETAIL MODAL
  void _openGstDetailModal(BuildContext context, String title, String amount) {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 540),
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                LucideIcons.fileCheck,
                                color: Color(0xFF2563EB),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(
                          LucideIcons.x,
                          size: 20,
                          color: Color(0xFF64748B),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Color(0xFFF1F5F9)),
                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Reported Value (Period: October 2026)',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            amount,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildDetailRow(
                    'Integrated GST (IGST)',
                    '₹2,37,73,49,924.52',
                  ),
                  _buildDetailRow('Central GST (CGST)', '₹79,24,49,974.84'),
                  _buildDetailRow('State GST (SGST)', '₹79,24,49,974.84'),
                  _buildDetailRow(
                    'B2B Taxable Invoices',
                    '142 Files Generated',
                  ),
                  _buildDetailRow(
                    'E-Way Bill Linked Supplies',
                    '100% Reconciled',
                  ),

                  const SizedBox(height: 22),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          AppSnackbar.show(
                            context,
                            'Exported GST JSON for Government Portal upload',
                            type: SnackType.info,
                          );
                        },
                        icon: const Icon(LucideIcons.download, size: 14),
                        label: const Text(
                          'Export JSON',
                          style: TextStyle(fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          AppSnackbar.show(
                            context,
                            '$title return filed & synced successfully!',
                            type: SnackType.success,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                        ),
                        child: const Text(
                          'File / Confirm Return',
                          style: TextStyle(fontWeight: FontWeight.bold),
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
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openBankTxModal(
    BuildContext context,
    _BankAccountData bank, {
    required bool isDeposit,
  }) {
    final amtCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '${isDeposit ? 'Deposit to' : 'Withdraw from'} ${bank.name}',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount (₹)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Notes',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text.trim()) ?? 0.0;
              if (amt <= 0) {
                AppSnackbar.show(
                  context,
                  'Enter an amount greater than 0',
                  type: SnackType.warning,
                );
                return;
              }
              try {
                final notifier = ref.read(accountingStateProvider.notifier);
                if (isDeposit) {
                  await notifier.depositToAccount(
                    accountId: bank.id,
                    amount: amt,
                    notes: notesCtrl.text.trim().isNotEmpty
                        ? notesCtrl.text.trim()
                        : 'Cash deposit',
                    date: dateStr,
                  );
                } else {
                  await notifier.withdrawFromAccount(
                    accountId: bank.id,
                    amount: amt,
                    notes: notesCtrl.text.trim().isNotEmpty
                        ? notesCtrl.text.trim()
                        : 'Cash withdrawal',
                    date: dateStr,
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  AppSnackbar.show(
                    context,
                    '${isDeposit ? 'Deposit' : 'Withdrawal'} recorded successfully',
                    type: SnackType.success,
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  AppSnackbar.show(
                    context,
                    'Transaction failed: $e',
                    type: SnackType.error,
                  );
                }
              }
            },
            child: Text(isDeposit ? 'Confirm Deposit' : 'Confirm Withdraw'),
          ),
        ],
      ),
    );
  }

  void _openBankTransferModal(BuildContext context, _BankAccountData fromBank) {
    final others = _bankAccounts.where((b) => b.id != fromBank.id).toList();
    if (others.isEmpty) return;
    String toAccId = others.first.id;
    final amtCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setModalState) => AlertDialog(
          title: Text('Transfer from ${fromBank.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: toAccId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Destination Account',
                  border: OutlineInputBorder(),
                ),
                items: others
                    .map(
                      (b) => DropdownMenuItem(value: b.id, child: Text(b.name)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => toAccId = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount (₹)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Notes',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final amt = double.tryParse(amtCtrl.text.trim()) ?? 0.0;
                if (amt <= 0) {
                  AppSnackbar.show(
                    context,
                    'Enter an amount greater than 0',
                    type: SnackType.warning,
                  );
                  return;
                }
                try {
                  await ref
                      .read(accountingStateProvider.notifier)
                      .transferBetweenAccounts(
                        fromAccId: int.tryParse(fromBank.id) ?? fromBank.id,
                        toAccId: int.tryParse(toAccId) ?? toAccId,
                        amount: amt,
                        notes: notesCtrl.text.trim().isNotEmpty
                            ? notesCtrl.text.trim()
                            : 'Internal transfer',
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    AppSnackbar.show(
                      context,
                      'Transfer completed successfully',
                      type: SnackType.success,
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    AppSnackbar.show(
                      context,
                      'Transfer failed: $e',
                      type: SnackType.error,
                    );
                  }
                }
              },
              child: const Text('Confirm Transfer'),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // HELPER FORMATTING
  // ══════════════════════════════════════════════════════════════════════════
  String _formatNumber(double amount) {
    return _formatIndianCurrency(amount);
  }

  String _formatIndianCurrency(double amount) {
    return SafeCurrencyFormatter.formatIndian(amount, withSymbol: false);
  }
}

class _AccountingTabItem {
  final String label;
  final IconData icon;
  const _AccountingTabItem(this.label, this.icon);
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
    return child;
  }

  @override
  bool shouldRebuild(_StickyTabNavDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

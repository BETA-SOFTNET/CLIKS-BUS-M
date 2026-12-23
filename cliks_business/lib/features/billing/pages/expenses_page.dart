import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/safe_currency_text.dart';
import '../expenses/models/expenses_models.dart';
import '../expenses/providers/expenses_state_provider.dart';

// ─── DATA MODELS ──────────────────────────────────────────────

class ExpenseRecordItem {
  final String voucherNo;
  final String date;
  String category;
  String description;
  String payee;
  double subtotal;
  String gstRate;
  double gstAmount;
  double itcClaim;
  double totalPaid;
  String paymentMode;
  String ref;

  ExpenseRecordItem({
    required this.voucherNo,
    required this.date,
    required this.category,
    required this.description,
    required this.payee,
    required this.subtotal,
    required this.gstRate,
    required this.gstAmount,
    required this.itcClaim,
    required this.totalPaid,
    required this.paymentMode,
    required this.ref,
  });
}

class SubscriptionRecordItem {
  final String id;
  String name;
  String vendor;
  String category;
  String frequency;
  String nextDueDate;
  String status;
  String autoPost;
  double cost;

  SubscriptionRecordItem({
    required this.id,
    required this.name,
    required this.vendor,
    required this.category,
    required this.frequency,
    required this.nextDueDate,
    required this.status,
    required this.autoPost,
    required this.cost,
  });
}

class BudgetRecordItem {
  String id;
  String categoryGroup;
  String budgetMonth;
  String teamMembers;
  List<BudgetTeamMemberModel> members;
  double monthlyBudget;
  double carriedForward;
  bool carryForward;
  double effectiveLimit;
  double actualSpent;
  double remainingBudget;
  String status;

  BudgetRecordItem({
    this.id = '',
    required this.categoryGroup,
    this.budgetMonth = 'December 2026',
    required this.teamMembers,
    this.members = const [],
    required this.monthlyBudget,
    this.carriedForward = 0.0,
    this.carryForward = false,
    double? effectiveLimit,
    required this.actualSpent,
    required this.remainingBudget,
    this.status = 'OPTIMAL',
  }) : effectiveLimit = effectiveLimit ?? (monthlyBudget + carriedForward);
}

class ReimbursementClaimItem {
  final String claimId;
  String employee;
  String description;
  String date;
  String time;
  double amount;
  String receipt;
  String status;

  ReimbursementClaimItem({
    required this.claimId,
    required this.employee,
    required this.description,
    required this.date,
    required this.time,
    required this.amount,
    required this.receipt,
    this.status = 'UNDER REVIEW',
  });
}

class _TabConfig {
  final String title;
  final IconData icon;
  final Color activeColor;

  _TabConfig({
    required this.title,
    required this.icon,
    required this.activeColor,
  });
}

// ─── HELPER: INDIAN CURRENCY FORMATTER ────────────────────────

String _formatIndianCurrency(double amount) {
  return SafeCurrencyFormatter.formatIndian(amount);
}

// ─── MAIN EXPENSES PAGE ───────────────────────────────────────

class ExpensesPage extends ConsumerStatefulWidget {
  const ExpensesPage({super.key});

  @override
  ConsumerState<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends ConsumerState<ExpensesPage> {
  // 0: Expenses Registry & ITC (Magenta #BE185D - Image 1)
  // 1: Recurring Subscriptions (Royal Blue #2563EB - Image 2)
  // 2: Department Budgets & Limits (Solid Purple #7C3AED - Image 6)
  // 3: Staff Reimbursements (Solid Emerald Green #059669 - Image 8)
  int _activeTab = 0;

  static const int _pageSize = 10;
  int _registryPage = 0;
  int _subscriptionsPage = 0;
  int _budgetsPage = 0;
  int _claimsPage = 0;

  List<T> _paginateList<T>(List<T> items, int page) {
    if (items.isEmpty) return const [];
    final maxPage = (items.length - 1) ~/ _pageSize;
    final safePage = page.clamp(0, maxPage);
    final start = safePage * _pageSize;
    final end = math.min(start + _pageSize, items.length);
    return items.sublist(start, end);
  }

  Widget _buildPaginationFooter({
    required int totalItems,
    required int currentPage,
    required String itemLabel,
    required ValueChanged<int> onPageChanged,
  }) {
    if (totalItems <= 0) return const SizedBox.shrink();
    final maxPage = (totalItems - 1) ~/ _pageSize;
    final safePage = currentPage.clamp(0, maxPage);
    final start = (safePage * _pageSize) + 1;
    final end = math.min((safePage + 1) * _pageSize, totalItems);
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
              Text(
                '${safePage + 1} / ${maxPage + 1}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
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

  List<BudgetRecordItem> get _filteredBudgets {
    final activeMonthFilter =
        _budgetMonthOptions.contains(_budgetMonthFilter)
            ? _budgetMonthFilter
            : 'All Months';
    return _budgets
        .where(
          (b) =>
              activeMonthFilter == 'All Months' ||
              b.budgetMonth == activeMonthFilter,
        )
        .toList();
  }

  List<ReimbursementClaimItem> get _filteredClaims {
    final q = _claimsSearchCtrl.text.trim().toLowerCase();
    return _claims.where((c) {
      final matchQ = q.isEmpty ||
          c.claimId.toLowerCase().contains(q) ||
          c.employee.toLowerCase().contains(q) ||
          c.description.toLowerCase().contains(q);
      final matchS = _claimsStatusFilter == 'All Claims' ||
          c.status.toUpperCase() == _claimsStatusFilter;
      return matchQ && matchS;
    }).toList();
  }

  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedCategory = 'All Categories';
  String _selectedMode = 'All Modes';
  String _budgetMonthFilter = 'All Months';
  final TextEditingController _claimsSearchCtrl = TextEditingController();
  String _claimsStatusFilter = 'All Claims';

  List<ExpenseRecordItem> get _expenses {
    final items = ref.read(expensesStateProvider).expenses.data;
    return items
        .map(
          (e) => ExpenseRecordItem(
            voucherNo: e.voucherNo,
            date: e.date,
            category: e.category,
            description: e.description.isNotEmpty ? e.description : e.title,
            payee: e.payee,
            subtotal: e.subtotal,
            gstRate: e.gstRate,
            gstAmount: e.gstAmount,
            itcClaim: e.itcClaim,
            totalPaid: e.totalPaid,
            paymentMode: e.paymentMode,
            ref: e.ref,
          ),
        )
        .toList();
  }

  List<SubscriptionRecordItem> get _subscriptions {
    final items = ref.read(expensesStateProvider).recurring.data;
    return items
        .map(
          (s) => SubscriptionRecordItem(
            id: s.id,
            name: s.title,
            vendor: s.vendor,
            category: s.category,
            frequency: s.frequency,
            nextDueDate: s.nextDueDate,
            status: s.status.toUpperCase(),
            autoPost: s.autoPost.toUpperCase(),
            cost: s.amount,
          ),
        )
        .toList();
  }

  List<BudgetRecordItem> get _budgets {
    final items = ref.read(expensesStateProvider).budgets.data;
    return items
        .map(
          (b) => BudgetRecordItem(
            id: b.id,
            categoryGroup: b.categoryGroup,
            budgetMonth: b.budgetMonth,
            teamMembers: b.teamMembers,
            members: b.members,
            monthlyBudget: b.monthlyBudget,
            carriedForward: b.carriedForward,
            carryForward: b.carryForward,
            effectiveLimit: b.effectiveLimit,
            actualSpent: b.actualSpent,
            remainingBudget: b.remainingBalance,
            status: b.status,
          ),
        )
        .toList();
  }

  List<String> get _budgetMonthOptions {
    final options = <String>{
      'All Months',
      'December 2026',
      'November 2026',
      for (final b in _budgets)
        if (b.budgetMonth.trim().isNotEmpty) b.budgetMonth.trim(),
    };
    return options.toList();
  }

  List<ReimbursementClaimItem> get _claims {
    final items = ref.read(expensesStateProvider).claims.data;
    return items
        .map(
          (c) => ReimbursementClaimItem(
            claimId: c.id,
            employee: c.employeeName,
            description: c.description,
            date: c.date,
            time: c.time,
            amount: c.amount,
            receipt: c.receipt,
            status: c.status,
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
          .read(expensesStateProvider.notifier)
          .initializeIfNeeded(activeTabIndex: _activeTab);
    });
  }

  void _selectTab(int index) {
    if (_activeTab != index) {
      setState(() => _activeTab = index);
    }
    ref.read(expensesStateProvider.notifier).loadTabIfNeeded(index);
  }

  Widget _buildExpensesInlineState({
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
                'Loading expenses data...',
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

  @override
  void dispose() {
    _searchCtrl.dispose();
    _claimsSearchCtrl.dispose();
    super.dispose();
  }

  double get _totalOperationalCosts {
    return ref.read(expensesStateProvider).totalOperationalCostsMtd;
  }

  double get _totalItcCredits {
    return ref.read(expensesStateProvider).totalItcCredits;
  }

  int get _activeSubscriptionsCount {
    return ref.read(expensesStateProvider).activeMonthlyRecurringsCount;
  }

  List<ExpenseRecordItem> get _filteredExpenses {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _expenses.where((e) {
      final matchesQuery = q.isEmpty ||
          e.voucherNo.toLowerCase().contains(q) ||
          e.date.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q) ||
          e.description.toLowerCase().contains(q) ||
          e.payee.toLowerCase().contains(q) ||
          e.paymentMode.toLowerCase().contains(q);

      final matchesCategory = _selectedCategory == 'All Categories' || e.category == _selectedCategory;
      final matchesMode = _selectedMode == 'All Modes' || e.paymentMode == _selectedMode;

      return matchesQuery && matchesCategory && matchesMode;
    }).toList();
  }

  // ─── ACTION MODALS ──────────────────────────────────────────

  void _showFeedbackSnackBar(String message, {bool isError = false, Color? color}) {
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

  void _openRecordExpenseDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _RecordExpenseDialog(
        onSubmit: (payload) async {
          await ref
              .read(expensesStateProvider.notifier)
              .createExpense(payload);
          if (!mounted) return;
          _selectTab(0);
          _showFeedbackSnackBar(
            'Expense "${payload['title'] ?? 'record'}" posted successfully.',
          );
        },
      ),
    );
  }

  void _openLodgeStaffClaimDialog() {
    ref.read(expensesStateProvider.notifier).ensureEmployeesLoaded();
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _LodgeStaffClaimDialog(
        onSubmit: (payload) async {
          await ref
              .read(expensesStateProvider.notifier)
              .createClaim(payload);
          if (!mounted) return;
          _selectTab(3);
          _showFeedbackSnackBar(
            'Reimbursement claim for "${payload['employee_name'] ?? 'staff'}" lodged.',
            color: const Color(0xFF7C3AED),
          );
        },
      ),
    );
  }

  void _openAddSubscriptionDialog({RecurringExpenseModel? initialSubscription}) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _AddRecurringSubscriptionDialog(
        initialSubscription: initialSubscription,
        onSubmit: (payload) async {
          final notifier = ref.read(expensesStateProvider.notifier);
          if (initialSubscription == null) {
            await notifier.createRecurring(payload);
            if (!mounted) return;
            _selectTab(1);
            _showFeedbackSnackBar(
              'Subscription "${payload['title'] ?? ''}" created.',
              color: const Color(0xFF2563EB),
            );
          } else {
            await notifier.updateRecurring(initialSubscription.id, payload);
            if (!mounted) return;
            _selectTab(1);
            _showFeedbackSnackBar(
              'Subscription "${payload['title'] ?? initialSubscription.title}" updated.',
              color: const Color(0xFF2563EB),
            );
          }
        },
      ),
    );
  }

  void _openSetTeamBudgetDialog({ExpenseBudgetModel? initialBudget}) {
    ref.read(expensesStateProvider.notifier).ensureEmployeesLoaded();
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _SetTeamBudgetDialog(
        initialBudget: initialBudget,
        onSubmit: (payload) async {
          final notifier = ref.read(expensesStateProvider.notifier);
          if (initialBudget == null) {
            await notifier.createBudget(payload);
            if (!mounted) return;
            _selectTab(2);
            _showFeedbackSnackBar(
              'Budget limit for "${payload['category'] ?? ''}" set successfully.',
              color: const Color(0xFF7C3AED),
            );
          } else {
            await notifier.updateBudget(initialBudget.id, payload);
            if (!mounted) return;
            _selectTab(2);
            _showFeedbackSnackBar(
              'Budget for "${payload['category'] ?? initialBudget.categoryGroup}" updated successfully.',
              color: const Color(0xFF7C3AED),
            );
          }
        },
      ),
    );
  }

  void _openRecordSpendingDialog(BudgetRecordItem b) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _RecordSpendingDialog(
        budget: b,
        onSubmit: (payload, amount) async {
          await ref.read(expensesStateProvider.notifier).createExpense(payload);
          await ref
              .read(expensesStateProvider.notifier)
              .loadTabIfNeeded(2, force: true);
          if (!mounted) return;
          _showFeedbackSnackBar(
            'Spending of ${_formatIndianCurrency(amount)} recorded for ${b.categoryGroup}.',
          );
        },
      ),
    );
  }

  RecurringExpenseModel? _findRecurringModel(String id) {
    final items = ref.read(expensesStateProvider).recurring.data;
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  ExpenseBudgetModel? _findBudgetModel(BudgetRecordItem b) {
    final items = ref.read(expensesStateProvider).budgets.data;
    if (b.id.isNotEmpty) {
      for (final item in items) {
        if (item.id == b.id) return item;
      }
    }
    for (final item in items) {
      if (item.categoryGroup == b.categoryGroup &&
          item.budgetMonth == b.budgetMonth) {
        return item;
      }
    }
    for (final item in items) {
      if (item.categoryGroup == b.categoryGroup) return item;
    }
    return null;
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    String confirmLabel = 'Delete',
    Color confirmColor = const Color(0xFFDC2626),
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(message, style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: confirmColor,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _handleSendWhatsAppReminder(SubscriptionRecordItem sub) async {
    try {
      final msg = await ref
          .read(expensesStateProvider.notifier)
          .sendRecurringReminder(sub.id, channel: 'whatsapp');
      _showFeedbackSnackBar(
        msg.isNotEmpty ? msg : 'WhatsApp reminder sent for "${sub.name}".',
      );
    } catch (e) {
      _showFeedbackSnackBar(e.toString(), isError: true);
    }
  }

  void _handleUnsupportedEmailReminder(SubscriptionRecordItem sub) {
    _showFeedbackSnackBar(
      'Email reminder channel is not supported by the current backend API for "${sub.name}". Use WA reminder instead.',
      isError: true,
    );
  }

  Future<void> _handleToggleRecurringStatus(SubscriptionRecordItem sub) async {
    final isCurrentlyActive = sub.status.toUpperCase() == 'ACTIVE';
    final nextStatus = isCurrentlyActive ? 'Paused' : 'Active';
    try {
      await ref
          .read(expensesStateProvider.notifier)
          .updateRecurring(sub.id, {
            'recurring_status': nextStatus,
            'status': nextStatus,
          });
      _showFeedbackSnackBar(
        isCurrentlyActive
            ? 'Subscription "${sub.name}" paused.'
            : 'Subscription "${sub.name}" resumed.',
        color: const Color(0xFF2563EB),
      );
    } catch (e) {
      _showFeedbackSnackBar(e.toString(), isError: true);
    }
  }

  Future<void> _handleDeleteSubscription(SubscriptionRecordItem sub) async {
    final confirmed = await _confirmAction(
      title: 'Delete Subscription',
      message: 'Delete recurring subscription "${sub.name}"?',
    );
    if (!confirmed) return;
    try {
      await ref
          .read(expensesStateProvider.notifier)
          .deleteRecurring(sub.id);
      _showFeedbackSnackBar('Subscription "${sub.name}" deleted.');
    } catch (e) {
      _showFeedbackSnackBar(e.toString(), isError: true);
    }
  }

  Future<void> _handleDeleteBudget(BudgetRecordItem b) async {
    final model = _findBudgetModel(b);
    if (model == null) return;
    final confirmed = await _confirmAction(
      title: 'Delete Budget',
      message: 'Delete budget limit for "${b.categoryGroup}"?',
    );
    if (!confirmed) return;
    try {
      await ref.read(expensesStateProvider.notifier).deleteBudget(model.id);
      _showFeedbackSnackBar('Budget for "${b.categoryGroup}" deleted.');
    } catch (e) {
      _showFeedbackSnackBar(e.toString(), isError: true);
    }
  }

  Future<void> _handleApproveClaim(ReimbursementClaimItem c) async {
    try {
      await ref.read(expensesStateProvider.notifier).approveClaim(c.claimId);
      _showFeedbackSnackBar('Claim "${c.claimId}" approved.');
    } catch (e) {
      _showFeedbackSnackBar(e.toString(), isError: true);
    }
  }

  Future<void> _handlePayClaim(ReimbursementClaimItem c) async {
    try {
      await ref.read(expensesStateProvider.notifier).payClaim(c.claimId);
      _showFeedbackSnackBar('Claim "${c.claimId}" marked as paid.');
    } catch (e) {
      _showFeedbackSnackBar(e.toString(), isError: true);
    }
  }

  Future<void> _handleRejectClaim(ReimbursementClaimItem c) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Reject Reimbursement Claim',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Rejection Reason *',
            hintText: 'e.g. Insufficient supporting documents',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = reasonCtrl.text.trim();
              if (text.isEmpty) return;
              Navigator.of(ctx).pop(text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Reject Claim'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (reason == null || reason.isEmpty) return;
    try {
      await ref
          .read(expensesStateProvider.notifier)
          .rejectClaim(c.claimId, reason);
      _showFeedbackSnackBar('Claim "${c.claimId}" rejected.');
    } catch (e) {
      _showFeedbackSnackBar(e.toString(), isError: true);
    }
  }

  Future<void> _handleDeleteClaim(ReimbursementClaimItem c) async {
    final confirmed = await _confirmAction(
      title: 'Delete Claim',
      message: 'Delete reimbursement claim "${c.claimId}"?',
    );
    if (!confirmed) return;
    try {
      await ref.read(expensesStateProvider.notifier).deleteClaim(c.claimId);
      _showFeedbackSnackBar('Claim "${c.claimId}" deleted.');
    } catch (e) {
      _showFeedbackSnackBar(e.toString(), isError: true);
    }
  }

  // ─── BUILD ROOT ──────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.watch(expensesStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;
    final isDesktop = !isMobile || screenWidth >= 768 || AppColors.isDesktopPlatform(context);

    if (isDesktop) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isMobile ? 12 : 24,
            isMobile ? 12 : 20,
            isMobile ? 12 : 24,
            isMobile ? 168 : 40,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── 1. TOP HEADER & ACTION BUTTONS (Image 1 & 2) ───
              _buildTopHeader(isMobile),
              const SizedBox(height: 20),

              // ─── 2. METRIC STAT CARDS (Image 1 & 2 vs Image 6 & 8) ───
              _buildMetricCards(isMobile),
              const SizedBox(height: 20),

              // ─── 3. FOUR TAB NAVIGATION BAR ───
              _buildTabBar(isMobile),
              const SizedBox(height: 18),

              // ─── 4. ACTIVE TAB CONTENT VIEW ───
              if (_activeTab == 0) _buildRegistryContent(isMobile),
              if (_activeTab == 1) _buildSubscriptionsContent(isMobile),
              if (_activeTab == 2) _buildBudgetsContent(isMobile),
              if (_activeTab == 3) _buildReimbursementsContent(isMobile),
            ],
          ),
        ),
      );
    }

    // ─── MOBILE OS REDESIGN (Android & iOS) ───
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 84),
        child: FloatingActionButton.extended(
          heroTag: 'mobile_expenses_record_fab',
          onPressed: _openRecordExpenseDialog,
          backgroundColor: const Color(0xFF166534),
          foregroundColor: Colors.white,
          elevation: 4,
          icon: const Icon(LucideIcons.plus, size: 16),
          label: const Text(
            'Record Expense',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.1,
            ),
          ),
        ),
      ),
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
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 160),
              sliver: SliverToBoxAdapter(
                child: Builder(
                  builder: (context) {
                    if (_activeTab == 0) return _buildRegistryContent(true);
                    if (_activeTab == 1) return _buildSubscriptionsContent(true);
                    if (_activeTab == 2) return _buildBudgetsContent(true);
                    if (_activeTab == 3) return _buildReimbursementsContent(true);
                    return const SizedBox.shrink();
                  },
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
                        LucideIcons.receipt,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'EXPENSES & COST AUDIT',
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
                    const SizedBox(width: 4),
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildHeroKpiChip(
                  'Total Paid',
                  _formatIndianCurrency(_totalOperationalCosts),
                  LucideIcons.trendingDown,
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Total ITC',
                  _formatIndianCurrency(_totalItcCredits),
                  LucideIcons.receipt,
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Subscriptions',
                  '$_activeSubscriptionsCount Active',
                  LucideIcons.calendar,
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Budgets',
                  '${_budgets.length} Depts',
                  LucideIcons.pieChart,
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
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
        ),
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
                  fontSize: 9,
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

  Widget _buildMobileTabNav() {
    final tabs = [
      const _ExpensesTabItem('Expenses Registry & ITC', LucideIcons.receipt),
      const _ExpensesTabItem('Recurring Subscriptions', LucideIcons.calendar),
      const _ExpensesTabItem('Department Budgets & Limits', LucideIcons.pieChart),
      const _ExpensesTabItem('Staff Reimbursements', LucideIcons.userCheck),
    ];

    return SizedBox(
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
  // 1. TOP HEADER (Image 1 & 2)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTopHeader(bool isMobile) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.trendingUp,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Expenses & Operational Costs',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Add operational spendings, manage departmental budgets, track GST Input Tax Credit (ITC), automate recurring bills, and process staff reimbursement claims.',
            style: TextStyle(
              fontSize: 12,
              color: Color(0xFF64748B),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildHeaderActionButton(
                  label: 'Lodge Staff Claim',
                  icon: LucideIcons.user,
                  color: const Color(0xFFBE185D),
                  borderColor: const Color(0xFFFDA4AF),
                  bgColor: const Color(0xFFFFF1F2),
                  onPressed: _openLodgeStaffClaimDialog,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _openRecordExpenseDialog,
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: const Text(
                    'Record Expense',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFBE185D),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final actions = Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildHeaderActionButton(
              label: 'Lodge Staff Claim',
              icon: LucideIcons.user,
              color: const Color(0xFFBE185D),
              borderColor: const Color(0xFFFDA4AF),
              bgColor: const Color(0xFFFFF1F2),
              onPressed: _openLodgeStaffClaimDialog,
            ),
            ElevatedButton.icon(
              onPressed: _openRecordExpenseDialog,
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text(
                'Record Expense',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.1,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFBE185D),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        );

        final titlePart = Row(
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
                LucideIcons.trendingUp,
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
                    'Expenses & Operational Costs',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Add operational spendings, manage departmental budgets, track GST Input Tax Credit (ITC), automate recurring bills, and process staff reimbursement claims.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        if (constraints.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titlePart,
              const SizedBox(height: 12),
              actions,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: titlePart),
            const SizedBox(width: 16),
            actions,
          ],
        );
      },
    );
  }

  Widget _buildHeaderActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required Color borderColor,
    required Color bgColor,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 2. METRIC STAT CARDS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMetricCards(bool isMobile) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final card1 = _buildSingleMetricCard(
          title: 'TOTAL OPERATIONAL COSTS (MTD)',
          value: _formatIndianCurrency(_totalOperationalCosts),
          icon: LucideIcons.trendingUp,
          iconColor: const Color(0xFFE11D48),
          iconBgColor: const Color(0xFFFFF1F2),
        );

        final card2 = _buildSingleMetricCard(
          title: 'GST INPUT TAX CREDITS (ITC)',
          value: _formatIndianCurrency(_totalItcCredits),
          icon: LucideIcons.percent,
          iconColor: const Color(0xFF2563EB),
          iconBgColor: const Color(0xFFEFF6FF),
        );

        final card3 = _buildSingleMetricCard(
          title: 'ACTIVE MONTHLY RECURRINGS',
          value: '$_activeSubscriptionsCount Automation',
          icon: LucideIcons.calendar,
          iconColor: const Color(0xFF7C3AED),
          iconBgColor: const Color(0xFFF3E8FF),
        );

        if (constraints.maxWidth < 650) {
          return Column(
            children: [
              card1,
              const SizedBox(height: 10),
              card2,
              const SizedBox(height: 10),
              card3,
            ],
          );
        }

        if (constraints.maxWidth < 950) {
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
              card3,
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: card1),
            const SizedBox(width: 14),
            Expanded(child: card2),
            const SizedBox(width: 14),
            Expanded(child: card3),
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
    required Color iconBgColor,
  }) {
    return AppCard(
      topAccentColor: iconColor,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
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
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 8),
                SafeCurrencyText(
                  formattedText: value,
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.6,
                    fontFeatures: AppTextStyles.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Icon(icon, size: 17, color: iconColor),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 3. FOUR TAB NAVIGATION BAR (Image 1, 2, 6, 8)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTabBar(bool isMobile) {
    final tabs = [
      _TabConfig(
        title: 'Expenses Registry & ITC',
        icon: LucideIcons.tag,
        activeColor: const Color(0xFFBE185D), // Magenta (Image 1)
      ),
      _TabConfig(
        title: 'Recurring Subscriptions',
        icon: LucideIcons.calendar,
        activeColor: const Color(0xFF2563EB), // Royal Blue (Image 2)
      ),
      _TabConfig(
        title: 'Department Budgets & Limits',
        icon: LucideIcons.barChart3,
        activeColor: const Color(0xFF7C3AED), // Solid Purple (Image 6)
      ),
      _TabConfig(
        title: 'Staff Reimbursements',
        icon: LucideIcons.user,
        activeColor: const Color(0xFF059669), // Solid Emerald Green (Image 8)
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
                        tab.title,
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
  // TAB 0: EXPENSES REGISTRY & ITC (Image 1)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildRegistryContent(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1.0),
        boxShadow: const [],
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Filter & Search Bar Row (Image 1)
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 680;

              final searchField = Container(
                height: isMobile ? 36 : 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(fontSize: isMobile ? 12 : 13, color: const Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'Search any column (date, payee, amount)...',
                    hintStyle: TextStyle(fontSize: isMobile ? 11.5 : 12.5, color: const Color(0xFF94A3B8)),
                    prefixIcon: Icon(LucideIcons.search, size: isMobile ? 14 : 16, color: const Color(0xFF94A3B8)),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(LucideIcons.x, size: isMobile ? 13 : 14, color: const Color(0xFF94A3B8)),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    contentPadding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 14, vertical: isMobile ? 8 : 11),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                  ),
                ),
              );

              final categoriesDropdown = Container(
                height: isMobile ? 36 : 42,
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCategory,
                    isExpanded: true,
                    icon: Icon(LucideIcons.chevronDown, size: isMobile ? 13 : 14, color: const Color(0xFF64748B)),
                    items: [
                      'All Categories',
                      'Rent',
                      'Freight & Logistics',
                      'sridharan',
                      'Utilities',
                      'Office Supplies',
                      'Software',
                      'Marketing',
                      'Travel',
                      'Maintenance',
                    ].map((c) => DropdownMenuItem(value: c, child: Text(c, style: TextStyle(fontSize: isMobile ? 11.5 : 12.5, color: const Color(0xFF334155)), overflow: TextOverflow.ellipsis))).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedCategory = val);
                    },
                  ),
                ),
              );

              final modesDropdown = Container(
                height: isMobile ? 36 : 42,
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedMode,
                    isExpanded: true,
                    icon: Icon(LucideIcons.chevronDown, size: isMobile ? 13 : 14, color: const Color(0xFF64748B)),
                    items: [
                      'All Modes',
                      'UPI',
                      'Net Banking',
                      'Credit Card',
                      'Debit Card',
                      'Cash',
                    ].map((m) => DropdownMenuItem(value: m, child: Text(m, style: TextStyle(fontSize: isMobile ? 11.5 : 12.5, color: const Color(0xFF334155))))).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedMode = val);
                    },
                  ),
                ),
              );

              if (isNarrow) {
                return Column(
                  children: [
                    searchField,
                    SizedBox(height: isMobile ? 8 : 10),
                    Row(
                      children: [
                        Expanded(child: categoriesDropdown),
                        SizedBox(width: isMobile ? 8 : 10),
                        Expanded(child: modesDropdown),
                      ],
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: 12),
                  SizedBox(width: 170, child: categoriesDropdown),
                  const SizedBox(width: 10),
                  SizedBox(width: 140, child: modesDropdown),
                ],
              );
            },
          ),
          SizedBox(height: isMobile ? 10 : 20),

          // Registry Table (Image 1): mobile card list on mobile, table on desktop/macOS
          if (isMobile)
            _buildMobileExpenseRegisterList()
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final minWidth = 1040.0;
                final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      // Header Row with Sort/Filter Pills (Image 1)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 10 : 20,
                          vertical: isMobile ? 8 : 16,
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1.0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(flex: 14, child: _buildSortableHeader('VOUCHER NO')),
                            Expanded(flex: 12, child: _buildSortableHeader('DATE')),
                            Expanded(flex: 20, child: _buildSortableHeader('CATEGORY DESCRIPTION')),
                            Expanded(flex: 16, child: _buildSortableHeader('PAYEE / MERCHANT')),
                            Expanded(flex: 14, child: _buildSortableHeader('GST SUBTOTAL')),
                            Expanded(flex: 14, child: _buildSortableHeader('ITC TAX CLAIM')),
                            Expanded(flex: 14, child: _buildSortableHeader('TOTAL PAID')),
                            Expanded(flex: 12, child: _buildSortableHeader('MODE')),
                          ],
                        ),
                      ),

                      // Rows
                      if (ref.read(expensesStateProvider).expenses.isLoading &&
                          _expenses.isEmpty)
                        _buildExpensesInlineState(
                          isLoading: true,
                          error: null,
                          hasData: false,
                          onRetry: () => ref
                              .read(expensesStateProvider.notifier)
                              .loadTabIfNeeded(0, force: true),
                          emptyTitle: 'No operational expenses recorded yet.',
                          emptySubtitle:
                              'Click "+ Record Expense" at the top to log operational costs and ITC claims.',
                        )
                      else if (ref.read(expensesStateProvider).expenses.error !=
                              null &&
                          _expenses.isEmpty)
                        _buildExpensesInlineState(
                          isLoading: false,
                          error: ref.read(expensesStateProvider).expenses.error,
                          hasData: false,
                          onRetry: () => ref
                              .read(expensesStateProvider.notifier)
                              .loadTabIfNeeded(0, force: true),
                          emptyTitle: 'No operational expenses recorded yet.',
                          emptySubtitle:
                              'Click "+ Record Expense" at the top to log operational costs and ITC claims.',
                        )
                      else if (_filteredExpenses.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 50),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: const Icon(LucideIcons.fileSpreadsheet, size: 22, color: Color(0xFF94A3B8)),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'No operational expenses recorded yet.',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Click "+ Record Expense" at the top to log operational costs and ITC claims.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._paginateList(_filteredExpenses, _registryPage).map((exp) {
                          return Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 10 : 20,
                              vertical: isMobile ? 7 : 16,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 14,
                                  child: Text(
                                    exp.voucherNo,
                                    style: TextStyle(
                                      fontSize: isMobile ? 11.5 : 13,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF065F46),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 12,
                                  child: Text(
                                    exp.date,
                                    style: TextStyle(
                                      fontSize: isMobile ? 11 : 12.5,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 20,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        exp.description,
                                        style: TextStyle(
                                          fontSize: isMobile ? 11.5 : 13,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        exp.category,
                                        style: TextStyle(
                                          fontSize: isMobile ? 10 : 11,
                                          color: const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    exp.payee,
                                    style: TextStyle(
                                      fontSize: isMobile ? 11.5 : 13,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 14,
                                  child: Text(
                                    _formatIndianCurrency(exp.subtotal),
                                    style: TextStyle(
                                      fontSize: isMobile ? 11.5 : 13,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF065F46),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 14,
                                  child: exp.itcClaim <= 0
                                      ? Wrap(
                                          spacing: 4,
                                          runSpacing: 2,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              _formatIndianCurrency(exp.itcClaim),
                                              style: TextStyle(
                                                fontSize: isMobile ? 11 : 12.5,
                                                fontWeight: FontWeight.bold,
                                                color: const Color(0xFF64748B),
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFEE2E2),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: const Text(
                                                'Blocked Sec 17(5)',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFFDC2626),
                                                ),
                                              ),
                                            ),
                                          ],
                                        )
                                      : Text(
                                          _formatIndianCurrency(exp.itcClaim),
                                          style: TextStyle(
                                            fontSize: isMobile ? 11.5 : 13,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFF2563EB),
                                          ),
                                        ),
                                ),
                                Expanded(
                                  flex: 14,
                                  child: Text(
                                    _formatIndianCurrency(exp.totalPaid),
                                    style: TextStyle(
                                      fontSize: isMobile ? 12 : 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF6D28D9),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 12,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isMobile ? 6 : 8,
                                        vertical: isMobile ? 2 : 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        exp.paymentMode,
                                        style: TextStyle(
                                          fontSize: isMobile ? 9.5 : 11,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF166534),
                                        ),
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
          if (!isMobile && _filteredExpenses.isNotEmpty)
            _buildPaginationFooter(
              totalItems: _filteredExpenses.length,
              currentPage: _registryPage,
              itemLabel: 'expenses',
              onPageChanged: (p) => setState(() => _registryPage = p),
            ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: RECURRING SUBSCRIPTIONS (Image 2)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildSubscriptionsContent(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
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
          // Header Row with Title and + Add Subscription button (Image 2)
          if (isMobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Active Recurring bills & Subscriptions',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _openAddSubscriptionDialog,
                    icon: const Icon(LucideIcons.plus, size: 13),
                    label: const Text(
                      '+ Add Subscription',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            )
          else
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                const Text(
                  'Active Recurring bills & Subscriptions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _openAddSubscriptionDialog,
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: const Text(
                    '+ Add Subscription',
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

          // Subscriptions Table (Image 2): mobile card list on mobile, table on desktop/macOS
          if (isMobile)
            _buildMobileSubscriptionsList()
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final minWidth = 980.0;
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
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 10 : 16,
                          vertical: isMobile ? 8 : 12,
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0)),
                            bottom: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Row(
                          children: const [
                            Expanded(flex: 18, child: _TableHeaderText('ID / NAME')),
                            Expanded(flex: 18, child: _TableHeaderText('VENDOR')),
                            Expanded(flex: 16, child: _TableHeaderText('CATEGORY NAME')),
                            Expanded(flex: 14, child: _TableHeaderText('FREQUENCY')),
                            Expanded(flex: 16, child: _TableHeaderText('NEXT DUE DATE')),
                            Expanded(flex: 12, child: _TableHeaderText('STATUS')),
                            Expanded(flex: 18, child: _TableHeaderText('AUTO-POST')),
                            Expanded(flex: 16, child: _TableHeaderText('RECURRING COST')),
                            Expanded(flex: 16, child: _TableHeaderText('ACTIONS')),
                          ],
                        ),
                      ),

                      // Rows
                      if (ref.read(expensesStateProvider).recurring.isLoading &&
                          _subscriptions.isEmpty)
                        _buildExpensesInlineState(
                          isLoading: true,
                          error: null,
                          hasData: false,
                          onRetry: () => ref
                              .read(expensesStateProvider.notifier)
                              .loadTabIfNeeded(1, force: true),
                          emptyTitle: 'No active recurring subscriptions found.',
                          emptySubtitle:
                              'Click "+ Add Subscription" to automate vendor and tool bills.',
                        )
                      else if (ref.read(expensesStateProvider).recurring.error !=
                              null &&
                          _subscriptions.isEmpty)
                        _buildExpensesInlineState(
                          isLoading: false,
                          error: ref.read(expensesStateProvider).recurring.error,
                          hasData: false,
                          onRetry: () => ref
                              .read(expensesStateProvider.notifier)
                              .loadTabIfNeeded(1, force: true),
                          emptyTitle: 'No active recurring subscriptions found.',
                          emptySubtitle:
                              'Click "+ Add Subscription" to automate vendor and tool bills.',
                        )
                      else if (_subscriptions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 60),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(LucideIcons.calendarClock, size: 28, color: Color(0xFF94A3B8)),
                                SizedBox(height: 12),
                                Text(
                                  'No active recurring subscriptions found.',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Click "+ Add Subscription" to automate vendor and tool bills.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._paginateList(_subscriptions, _subscriptionsPage).map((sub) {
                          return Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 10 : 16,
                              vertical: isMobile ? 7 : 16,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 18,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sub.name,
                                        style: TextStyle(
                                          fontSize: isMobile ? 11.5 : 13,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                      Text(
                                        sub.id,
                                        style: TextStyle(
                                          fontSize: isMobile ? 10 : 11,
                                          color: const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 18,
                                  child: Text(
                                    sub.vendor,
                                    style: TextStyle(
                                      fontSize: isMobile ? 11 : 13,
                                      color: const Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    sub.category,
                                    style: TextStyle(
                                      fontSize: isMobile ? 11 : 12.5,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 14,
                                  child: Text(
                                    sub.frequency,
                                    style: TextStyle(
                                      fontSize: isMobile ? 11 : 12.5,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    sub.nextDueDate,
                                    style: TextStyle(
                                      fontSize: isMobile ? 11 : 12.5,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 12,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isMobile ? 6 : 8,
                                        vertical: isMobile ? 2 : 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        sub.status,
                                        style: TextStyle(
                                          fontSize: isMobile ? 9.5 : 10.5,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF166534),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 18,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        sub.autoPost,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: isMobile ? 9.5 : 10.5,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF2563EB),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    _formatIndianCurrency(sub.cost),
                                    style: TextStyle(
                                      fontSize: isMobile ? 12 : 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF6D28D9),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: [
                                        _buildSubActionChip(
                                          label: 'WA',
                                          bgColor: const Color(0xFFDCFCE7),
                                          textColor: const Color(0xFF166534),
                                          onTap: () => _handleSendWhatsAppReminder(sub),
                                        ),
                                        _buildSubActionChip(
                                          label: 'Email',
                                          bgColor: const Color(0xFFEEF2FF),
                                          textColor: const Color(0xFF4F46E5),
                                          onTap: () => _handleUnsupportedEmailReminder(sub),
                                        ),
                                        _buildSubActionChip(
                                          label: sub.status.toUpperCase() == 'ACTIVE'
                                              ? 'Pause'
                                              : 'Resume',
                                          bgColor: const Color(0xFFFEF3C7),
                                          textColor: const Color(0xFFB45309),
                                          onTap: () => _handleToggleRecurringStatus(sub),
                                        ),
                                        _buildSubActionChip(
                                          label: 'Edit',
                                          bgColor: const Color(0xFFEFF6FF),
                                          textColor: const Color(0xFF2563EB),
                                          onTap: () => _openAddSubscriptionDialog(
                                            initialSubscription: _findRecurringModel(sub.id),
                                          ),
                                        ),
                                        _buildSubActionChip(
                                          label: 'Delete',
                                          bgColor: const Color(0xFFFEE2E2),
                                          textColor: const Color(0xFFDC2626),
                                          onTap: () => _handleDeleteSubscription(sub),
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
          if (!isMobile && _subscriptions.isNotEmpty)
            _buildPaginationFooter(
              totalItems: _subscriptions.length,
              currentPage: _subscriptionsPage,
              itemLabel: 'subscriptions',
              onPageChanged: (p) => setState(() => _subscriptionsPage = p),
            ),
        ],
      ),
    );
  }

  Widget _buildSubActionChip({
    required String label,
    required Color bgColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 2: DEPARTMENT BUDGETS & LIMITS (Image 6)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildBudgetsContent(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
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
          // Header Row with Title, Subtitle, Month Filter and + Set Budget Limit (Image 3)
          LayoutBuilder(
            builder: (context, headerConstraints) {
              final titleBlock = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Departmental Budgets & Spending Limits',
                    style: TextStyle(
                      fontSize: isMobile ? 14 : 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Track monthly department allocations, team quotas, and auto-carry forward unused balances.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              );

              final controls = Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Month:',
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _budgetMonthOptions.contains(_budgetMonthFilter)
                                ? _budgetMonthFilter
                                : 'All Months',
                            icon: const Icon(LucideIcons.chevronDown, size: 14, color: Color(0xFF64748B)),
                            items: _budgetMonthOptions
                                .map((m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(m, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _budgetMonthFilter = v);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: _openSetTeamBudgetDialog,
                    icon: Icon(LucideIcons.plus, size: isMobile ? 13 : 14),
                    label: Text(
                      'Set Budget Limit',
                      style: TextStyle(fontSize: isMobile ? 11.5 : 12.5, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFBE185D),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: isMobile ? 7 : 9),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              );

              if (isMobile || headerConstraints.maxWidth < 680) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleBlock,
                    const SizedBox(height: 12),
                    controls,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: titleBlock),
                  const SizedBox(width: 12),
                  Flexible(child: controls),
                ],
              );
            },
          ),
          SizedBox(height: isMobile ? 10 : 18),

          // Budgets Table: mobile card list on mobile, table on desktop/macOS
          if (isMobile)
            _buildMobileBudgetsList()
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final minWidth = 980.0;
                final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 10 : 16,
                          vertical: isMobile ? 8 : 12,
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0)),
                            bottom: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Row(
                          children: const [
                            Expanded(flex: 15, child: _TableHeaderText('CATEGORY GROUP')),
                            Expanded(flex: 14, child: _TableHeaderText('BUDGET MONTH')),
                            Expanded(flex: 13, child: _TableHeaderText('MONTHLY BUDGET')),
                            Expanded(flex: 13, child: _TableHeaderText('CARRIED FORWARD')),
                            Expanded(flex: 13, child: _TableHeaderText('EFFECTIVE LIMIT')),
                            Expanded(flex: 12, child: _TableHeaderText('ACTUAL SPENT')),
                            Expanded(flex: 14, child: _TableHeaderText('REMAINING BALANCE')),
                            Expanded(flex: 11, child: _TableHeaderText('STATUS')),
                            Expanded(flex: 24, child: _TableHeaderText('ACTIONS')),
                          ],
                        ),
                      ),
                      if (ref.read(expensesStateProvider).budgets.isLoading &&
                          _budgets.isEmpty)
                        _buildExpensesInlineState(
                          isLoading: true,
                          error: null,
                          hasData: false,
                          onRetry: () => ref
                              .read(expensesStateProvider.notifier)
                              .loadTabIfNeeded(2, force: true),
                          emptyTitle: 'No department budgets configured yet.',
                          emptySubtitle:
                              'Click "+ Set Budget Limit" to allocate a department budget.',
                        )
                      else if (ref.read(expensesStateProvider).budgets.error !=
                              null &&
                          _budgets.isEmpty)
                        _buildExpensesInlineState(
                          isLoading: false,
                          error: ref.read(expensesStateProvider).budgets.error,
                          hasData: false,
                          onRetry: () => ref
                              .read(expensesStateProvider.notifier)
                              .loadTabIfNeeded(2, force: true),
                          emptyTitle: 'No department budgets configured yet.',
                          emptySubtitle:
                              'Click "+ Set Budget Limit" to allocate a department budget.',
                        )
                      else if (_budgets.isEmpty)
                        _buildExpensesInlineState(
                          isLoading: false,
                          error: null,
                          hasData: false,
                          onRetry: () => ref
                              .read(expensesStateProvider.notifier)
                              .loadTabIfNeeded(2, force: true),
                          emptyTitle: 'No department budgets configured yet.',
                          emptySubtitle:
                              'Click "+ Set Budget Limit" to allocate a department budget.',
                        )
                      else
                        ..._buildDesktopBudgetRows(isMobile),
                    ],
                  ),
                ),
              );
            },
          ),
          if (!isMobile && _filteredBudgets.isNotEmpty)
            _buildPaginationFooter(
              totalItems: _filteredBudgets.length,
              currentPage: _budgetsPage,
              itemLabel: 'budgets',
              onPageChanged: (p) => setState(() => _budgetsPage = p),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildDesktopBudgetRows(bool isMobile) {
    final activeMonthFilter =
        _budgetMonthOptions.contains(_budgetMonthFilter)
            ? _budgetMonthFilter
            : 'All Months';
    final filteredBudgets = _filteredBudgets;
    if (filteredBudgets.isEmpty) {
      return [
        _buildExpensesInlineState(
          isLoading: false,
          error: null,
          hasData: false,
          onRetry: () => setState(() => _budgetMonthFilter = 'All Months'),
          emptyTitle: 'No budgets found for "$activeMonthFilter".',
          emptySubtitle:
              'Switch Month filter to "All Months" or click "+ Set Budget Limit".',
        ),
      ];
    }
    return _paginateList(filteredBudgets, _budgetsPage).map((b) {
      final upperStatus = b.status.toUpperCase();
      final isExceeded =
          upperStatus.contains('EXCEED') || upperStatus.contains('OVER');
      final isWarning =
          upperStatus.contains('WARN') || upperStatus.contains('NEAR');
      final statusBg = isExceeded
          ? const Color(0xFFFEE2E2)
          : (isWarning
              ? const Color(0xFFFEF3C7)
              : const Color(0xFFDCFCE7));
      final statusFg = isExceeded
          ? const Color(0xFFDC2626)
          : (isWarning
              ? const Color(0xFFB45309)
              : const Color(0xFF166534));

      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 10 : 16,
          vertical: isMobile ? 7 : 14,
        ),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0xFFF1F5F9)),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 15,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _openSetTeamBudgetDialog(
                    initialBudget: _findBudgetModel(b),
                  ),
                  child: Text(
                    b.categoryGroup,
                    style: TextStyle(
                      fontSize: isMobile ? 11.5 : 13,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF6D28D9),
                      decoration: TextDecoration.underline,
                      decorationColor: const Color(0xFF6D28D9),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 14,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    b.budgetMonth,
                    style: TextStyle(
                      fontSize: isMobile ? 10.5 : 11.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 13,
              child: Text(
                _formatIndianCurrency(b.monthlyBudget),
                style: TextStyle(
                  fontSize: isMobile ? 11.5 : 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                  fontFeatures: AppTextStyles.tabularFigures,
                ),
              ),
            ),
            Expanded(
              flex: 13,
              child: Text(
                _formatIndianCurrency(b.carriedForward),
                style: TextStyle(
                  fontSize: isMobile ? 11.5 : 13,
                  color: const Color(0xFF94A3B8),
                  fontFeatures: AppTextStyles.tabularFigures,
                ),
              ),
            ),
            Expanded(
              flex: 13,
              child: Text(
                _formatIndianCurrency(b.effectiveLimit),
                style: TextStyle(
                  fontSize: isMobile ? 11.5 : 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                  fontFeatures: AppTextStyles.tabularFigures,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                _formatIndianCurrency(b.actualSpent),
                style: TextStyle(
                  fontSize: isMobile ? 11.5 : 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF7C3AED),
                  fontFeatures: AppTextStyles.tabularFigures,
                ),
              ),
            ),
            Expanded(
              flex: 14,
              child: Text(
                _formatIndianCurrency(b.remainingBudget),
                style: TextStyle(
                  fontSize: isMobile ? 11.5 : 13,
                  fontWeight: FontWeight.bold,
                  color: (b.remainingBudget <= 0 && b.actualSpent > 0)
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF059669),
                  fontFeatures: AppTextStyles.tabularFigures,
                ),
              ),
            ),
            Expanded(
              flex: 11,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 6 : 9,
                    vertical: isMobile ? 2.5 : 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    upperStatus,
                    style: TextStyle(
                      fontSize: isMobile ? 9.5 : 10,
                      fontWeight: FontWeight.bold,
                      color: statusFg,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 24,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InkWell(
                    onTap: () => _openRecordSpendingDialog(b),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        '+ Record Expense',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _openSetTeamBudgetDialog(
                      initialBudget: _findBudgetModel(b),
                    ),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _handleDeleteBudget(b),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Delete',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFDC2626),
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
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 3: STAFF REIMBURSEMENTS (Image 8)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildReimbursementsContent(bool isMobile) {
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
          // Header inside white card with Search & Status Filter (Image 5)
          LayoutBuilder(
            builder: (context, headerConstraints) {
              final titleBlock = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Employee Reimbursements & Travel claims',
                    style: TextStyle(
                      fontSize: isMobile ? 14 : 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Review claims, approve or reject expenses, and disburse reimbursements.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              );

              final controls = Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: isMobile ? double.infinity : 220,
                    height: 36,
                    child: TextField(
                      controller: _claimsSearchCtrl,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 12),
                      decoration: InputDecoration(
                        hintText: 'Search by ID, staff, purpose...',
                        hintStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                        prefixIcon: const Icon(LucideIcons.search, size: 14, color: Color(0xFF94A3B8)),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Status:',
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: false,
                              value: _claimsStatusFilter,
                              icon: const Icon(LucideIcons.chevronDown, size: 14, color: Color(0xFF64748B)),
                              items: [
                                DropdownMenuItem(
                                  value: 'All Claims',
                                  child: Text(
                                    'All Claims (${_claims.length})',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const DropdownMenuItem(value: 'PAID', child: Text('PAID', style: TextStyle(fontSize: 12))),
                                const DropdownMenuItem(value: 'APPROVED', child: Text('APPROVED', style: TextStyle(fontSize: 12))),
                                const DropdownMenuItem(value: 'UNDER REVIEW', child: Text('UNDER REVIEW', style: TextStyle(fontSize: 12))),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _claimsStatusFilter = v);
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );

              if (isMobile || headerConstraints.maxWidth < 680) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleBlock,
                    const SizedBox(height: 12),
                    controls,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: titleBlock),
                  const SizedBox(width: 12),
                  Flexible(child: controls),
                ],
              );
            },
          ),
          SizedBox(height: isMobile ? 10 : 18),

          // Claims Table: mobile card list on mobile, table on desktop/macOS
          if (isMobile)
            _buildMobileClaimsList()
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final minWidth = 980.0;
                final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 16, vertical: isMobile ? 8 : 12),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0)),
                            bottom: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Row(
                          children: const [
                            Expanded(flex: 15, child: _TableHeaderText('CLAIM ID')),
                            Expanded(flex: 14, child: _TableHeaderText('EMPLOYEE PROFILE')),
                            Expanded(flex: 18, child: _TableHeaderText('CLAIM PURPOSE DESCRIPTION')),
                            Expanded(flex: 12, child: _TableHeaderText('LODGE DATE')),
                            Expanded(flex: 18, child: _TableHeaderText('SUPPORTING DOCUMENTS')),
                            Expanded(flex: 11, child: _TableHeaderText('STATUS')),
                            Expanded(flex: 12, child: _TableHeaderText('CLAIM AMOUNT')),
                            Expanded(flex: 20, child: _TableHeaderText('ACTIONS')),
                          ],
                        ),
                      ),
                      if (ref.read(expensesStateProvider).claims.isLoading &&
                          _claims.isEmpty)
                        _buildExpensesInlineState(
                          isLoading: true,
                          error: null,
                          hasData: false,
                          onRetry: () => ref
                              .read(expensesStateProvider.notifier)
                              .loadTabIfNeeded(3, force: true),
                          emptyTitle: 'No staff reimbursement claims lodged yet.',
                          emptySubtitle:
                              'Click "Lodge Staff Claim" at the top to file an employee expense reimbursement.',
                        )
                      else if (ref.read(expensesStateProvider).claims.error !=
                              null &&
                          _claims.isEmpty)
                        _buildExpensesInlineState(
                          isLoading: false,
                          error: ref.read(expensesStateProvider).claims.error,
                          hasData: false,
                          onRetry: () => ref
                              .read(expensesStateProvider.notifier)
                              .loadTabIfNeeded(3, force: true),
                          emptyTitle: 'No staff reimbursement claims lodged yet.',
                          emptySubtitle:
                              'Click "Lodge Staff Claim" at the top to file an employee expense reimbursement.',
                        )
                      else if (_claims.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 50),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(LucideIcons.receipt, size: 28, color: Color(0xFF94A3B8)),
                                SizedBox(height: 12),
                                Text(
                                  'No staff reimbursement claims lodged yet.',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Click "Lodge Staff Claim" at the top to file an employee expense reimbursement.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._paginateList(_filteredClaims, _claimsPage).map((c) {
                          final isPaid = c.status.toUpperCase() == 'PAID';
                          final isApproved = c.status.toUpperCase() == 'APPROVED';
                          final statusBg = isPaid
                              ? const Color(0xFFDCFCE7)
                              : (isApproved ? const Color(0xFFDBEAFE) : const Color(0xFFFEE2E2));
                          final statusFg = isPaid
                              ? const Color(0xFF166534)
                              : (isApproved ? const Color(0xFF1D4ED8) : const Color(0xFF991B1B));
                          final hasViewFile = c.receipt.contains('View File') || c.receipt.contains('.txt') || c.receipt.contains('upli');
                          return Container(
                            padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 16, vertical: isMobile ? 7 : 16),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                            ),
                            child: Row(
                              children: [
                                Expanded(flex: 15, child: Text(c.claimId, style: TextStyle(fontSize: isMobile ? 11.5 : 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF065F46)))),
                                Expanded(flex: 14, child: Text(c.employee, style: TextStyle(fontSize: isMobile ? 11.5 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)))),
                                Expanded(flex: 18, child: Text(c.description, style: TextStyle(fontSize: isMobile ? 11 : 12.5, color: const Color(0xFF475569)))),
                                Expanded(flex: 12, child: Text(c.date, style: TextStyle(fontSize: isMobile ? 11 : 12, color: const Color(0xFF64748B)))),
                                Expanded(
                                  flex: 18,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(c.receipt, style: TextStyle(fontSize: isMobile ? 11 : 12, color: const Color(0xFF475569))),
                                      if (hasViewFile)
                                        const Padding(
                                          padding: EdgeInsets.only(top: 2),
                                          child: Text(
                                            'View File',
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6D28D9)),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 11,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 8, vertical: isMobile ? 2.5 : 3),
                                      decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(10)),
                                      child: Text(c.status, style: TextStyle(fontSize: isMobile ? 9.5 : 10, fontWeight: FontWeight.bold, color: statusFg)),
                                    ),
                                  ),
                                ),
                                Expanded(flex: 12, child: Text(_formatIndianCurrency(c.amount), style: TextStyle(fontSize: isMobile ? 12 : 13, fontWeight: FontWeight.bold, color: const Color(0xFF6D28D9)))),
                                Expanded(
                                  flex: 20,
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      if (isPaid)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                          decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(6)),
                                          child: const Text('✓ Paid & Settled', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF166534))),
                                        )
                                      else ...[
                                        if (!isApproved && c.status.toUpperCase() != 'REJECTED')
                                          InkWell(
                                            onTap: () => _handleApproveClaim(c),
                                            borderRadius: BorderRadius.circular(6),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                              decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(6)),
                                              child: const Text('Approve', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF166534))),
                                            ),
                                          ),
                                        if (c.status.toUpperCase() != 'REJECTED')
                                          InkWell(
                                            onTap: () => _handlePayClaim(c),
                                            borderRadius: BorderRadius.circular(6),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                              decoration: BoxDecoration(color: const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(6)),
                                              child: const Text('Mark as Paid', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8))),
                                            ),
                                          ),
                                        if (c.status.toUpperCase() != 'REJECTED')
                                          InkWell(
                                            onTap: () => _handleRejectClaim(c),
                                            borderRadius: BorderRadius.circular(6),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                              decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(6)),
                                              child: const Text('Reject', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                                            ),
                                          ),
                                      ],
                                      InkWell(
                                        onTap: () => _handleDeleteClaim(c),
                                        borderRadius: BorderRadius.circular(6),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                          decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(6)),
                                          child: const Text('Delete', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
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
          if (!isMobile && _filteredClaims.isNotEmpty)
            _buildPaginationFooter(
              totalItems: _filteredClaims.length,
              currentPage: _claimsPage,
              itemLabel: 'claims',
              onPageChanged: (p) => setState(() => _claimsPage = p),
            ),
        ],
      ),
    );
  }

  Widget _buildMobileExpenseRegisterList() {
    final expAsync = ref.read(expensesStateProvider).expenses;
    if ((expAsync.isLoading || expAsync.error != null) && _expenses.isEmpty) {
      return _buildExpensesInlineState(
        isLoading: expAsync.isLoading,
        error: expAsync.error,
        hasData: false,
        onRetry: () => ref
            .read(expensesStateProvider.notifier)
            .loadTabIfNeeded(0, force: true),
        emptyTitle: 'No operational expenses recorded yet.',
        emptySubtitle:
            'Click "+ Record Expense" at the top to log operational costs and ITC claims.',
      );
    }
    if (_filteredExpenses.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  LucideIcons.fileSpreadsheet,
                  size: 22,
                  color: Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'No operational expenses recorded yet.',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Click "+ Record Expense" at the top to log operational costs and ITC claims.',
                style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        ..._paginateList(_filteredExpenses, _registryPage).map((exp) {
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
              // Row 1: Description & Total Paid
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      exp.description,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatIndianCurrency(exp.totalPaid),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Row 2: Category, Voucher & Mode
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        exp.voucherNo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF065F46),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      exp.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      exp.paymentMode,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Row 3: Payee & Date
              Row(
                children: [
                  const Icon(LucideIcons.store, size: 12, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      exp.payee,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(LucideIcons.calendar, size: 12, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Text(
                    exp.date,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 8),

              // Row 4: Subtotal & ITC Claim
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'GST Subtotal: ${_formatIndianCurrency(exp.subtotal)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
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
                      'ITC Claim: ${_formatIndianCurrency(exp.itcClaim)}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
      _buildPaginationFooter(
        totalItems: _filteredExpenses.length,
        currentPage: _registryPage,
        itemLabel: 'expenses',
        onPageChanged: (p) => setState(() => _registryPage = p),
      ),
    ],
    );
  }

  Widget _buildMobileSubscriptionsList() {
    final recAsync = ref.read(expensesStateProvider).recurring;
    if ((recAsync.isLoading || recAsync.error != null) && _subscriptions.isEmpty) {
      return _buildExpensesInlineState(
        isLoading: recAsync.isLoading,
        error: recAsync.error,
        hasData: false,
        onRetry: () => ref
            .read(expensesStateProvider.notifier)
            .loadTabIfNeeded(1, force: true),
        emptyTitle: 'No active recurring subscriptions found.',
        emptySubtitle:
            'Click "+ Add Subscription" to automate vendor and tool bills.',
      );
    }
    if (_subscriptions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(LucideIcons.calendarClock, size: 28, color: Color(0xFF94A3B8)),
              SizedBox(height: 12),
              Text(
                'No active recurring subscriptions found.',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF475569),
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Click "+ Add Subscription" to automate vendor and tool bills.',
                style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        ..._paginateList(_subscriptions, _subscriptionsPage).map((sub) {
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
              // Row 1: Name & Cost & Delete action
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sub.name,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          sub.id,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatIndianCurrency(sub.cost),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(
                      LucideIcons.trash2,
                      size: 14,
                      color: Color(0xFFDC2626),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () {
                      setState(() => _subscriptions.remove(sub));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Subscription "${sub.name}" deleted.'),
                          backgroundColor: const Color(0xFFDC2626),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Row 2: Vendor, Status & Frequency
              Row(
                children: [
                  const Icon(LucideIcons.store, size: 12, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      sub.vendor,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      sub.status,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      sub.frequency,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 8),

              // Row 3: Category, Next Due Date & Auto-Post
              Row(
                children: [
                  Expanded(
                    child: Text(
                      sub.category,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(LucideIcons.calendar, size: 12, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Text(
                    'Due: ${sub.nextDueDate}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      sub.autoPost,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
      _buildPaginationFooter(
        totalItems: _subscriptions.length,
        currentPage: _subscriptionsPage,
        itemLabel: 'subscriptions',
        onPageChanged: (p) => setState(() => _subscriptionsPage = p),
      ),
    ],
    );
  }

  Widget _buildMobileBudgetsList() {
    final budAsync = ref.read(expensesStateProvider).budgets;
    if ((budAsync.isLoading || budAsync.error != null || _budgets.isEmpty) &&
        _budgets.isEmpty) {
      return _buildExpensesInlineState(
        isLoading: budAsync.isLoading,
        error: budAsync.error,
        hasData: false,
        onRetry: () => ref
            .read(expensesStateProvider.notifier)
            .loadTabIfNeeded(2, force: true),
        emptyTitle: 'No department budgets configured yet.',
        emptySubtitle:
            'Click "+ Set Budget Limit" to allocate a department budget.',
      );
    }
    final activeMonthFilter =
        _budgetMonthOptions.contains(_budgetMonthFilter)
            ? _budgetMonthFilter
            : 'All Months';
    final filteredBudgets = _budgets
        .where(
          (b) =>
              activeMonthFilter == 'All Months' ||
              b.budgetMonth == activeMonthFilter,
        )
        .toList();
    if (filteredBudgets.isEmpty) {
      return _buildExpensesInlineState(
        isLoading: false,
        error: null,
        hasData: false,
        onRetry: () => setState(() => _budgetMonthFilter = 'All Months'),
        emptyTitle: 'No budgets found for "$activeMonthFilter".',
        emptySubtitle:
            'Switch Month filter to "All Months" or click "+ Set Budget Limit".',
      );
    }
    return Column(
      children: [
        ..._paginateList(filteredBudgets, _budgetsPage).map((b) {
        final denom = b.effectiveLimit > 0 ? b.effectiveLimit : b.monthlyBudget;
        final spentPct = denom > 0
            ? (b.actualSpent / denom).clamp(0.0, 1.0)
            : 0.0;
        final isOptimal = b.status.toUpperCase() == 'OPTIMAL';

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
              // Row 1: Category Group & Status & Edit
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _openSetTeamBudgetDialog(initialBudget: _findBudgetModel(b)),
                      child: Text(
                        b.categoryGroup,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6D28D9),
                          decoration: TextDecoration.underline,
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
                      color: isOptimal
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      b.status,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isOptimal
                            ? const Color(0xFF166534)
                            : const Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Row 2: Budget Month & Team Members
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      b.budgetMonth,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.users, size: 12, color: Color(0xFF64748B)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          b.members.isNotEmpty
                              ? '${b.members.length} members'
                              : (b.teamMembers.isNotEmpty
                                  ? b.teamMembers
                                  : 'No members'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Row 3: Financial metrics (Monthly, Carried, Effective, Spent, Remaining)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Effective Limit',
                          style: TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _formatIndianCurrency(b.effectiveLimit),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (b.carriedForward > 0)
                          Text(
                            'Budget: ${_formatIndianCurrency(b.monthlyBudget)}',
                            style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          'Actual Spent',
                          style: TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _formatIndianCurrency(b.actualSpent),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF7C3AED),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Remaining',
                          style: TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            _formatIndianCurrency(b.remainingBudget),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF059669),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: spentPct,
                  backgroundColor: const Color(0xFFF1F5F9),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    spentPct > 0.9
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF059669),
                  ),
                  minHeight: 5,
                ),
              ),
              const SizedBox(height: 10),

              // Row 4: Actions (Record Spending + Edit + Delete)
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _openRecordSpendingDialog(b),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(
                              LucideIcons.wallet,
                              size: 12,
                              color: Color(0xFF166534),
                            ),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Record Spending',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF166534),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(
                          LucideIcons.penSquare,
                          size: 14,
                          color: Color(0xFF64748B),
                        ),
                        onPressed: () => _openSetTeamBudgetDialog(
                          initialBudget: _findBudgetModel(b),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 14,
                          color: Color(0xFFDC2626),
                        ),
                        onPressed: () => _handleDeleteBudget(b),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      }),
      _buildPaginationFooter(
        totalItems: filteredBudgets.length,
        currentPage: _budgetsPage,
        itemLabel: 'budgets',
        onPageChanged: (p) => setState(() => _budgetsPage = p),
      ),
    ],
    );
  }

  Widget _buildMobileClaimsList() {
    final clmAsync = ref.read(expensesStateProvider).claims;
    if ((clmAsync.isLoading || clmAsync.error != null) && _claims.isEmpty) {
      return _buildExpensesInlineState(
        isLoading: clmAsync.isLoading,
        error: clmAsync.error,
        hasData: false,
        onRetry: () => ref
            .read(expensesStateProvider.notifier)
            .loadTabIfNeeded(3, force: true),
        emptyTitle: 'No staff reimbursement claims lodged yet.',
        emptySubtitle:
            'Click "Lodge Staff Claim" at the top to file an employee expense reimbursement.',
      );
    }
    if (_claims.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(LucideIcons.receipt, size: 28, color: Color(0xFF94A3B8)),
              SizedBox(height: 12),
              Text(
                'No staff reimbursement claims lodged yet.',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF475569),
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Click "Lodge Staff Claim" at the top to file an employee expense reimbursement.',
                style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      );
    }

    final claimsToShow = _filteredClaims;
    return Column(
      children: [
        ..._paginateList(claimsToShow, _claimsPage).map((c) {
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
              // Row 1: Employee, Amount & Delete
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.employee,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Claim: ${c.claimId}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatIndianCurrency(c.amount),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(
                      LucideIcons.trash2,
                      size: 14,
                      color: Color(0xFFDC2626),
                    ),
                    onPressed: () => _handleDeleteClaim(c),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Row 2: Purpose description
              Text(
                c.description,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 8),

              // Row 3: Date, Receipt details & Status
              Row(
                children: [
                  const Icon(LucideIcons.calendar, size: 12, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Text(
                    c.date,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(LucideIcons.fileText, size: 12, color: Color(0xFF2563EB)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      c.receipt,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      c.status,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
      _buildPaginationFooter(
        totalItems: claimsToShow.length,
        currentPage: _claimsPage,
        itemLabel: 'claims',
        onPageChanged: (p) => setState(() => _claimsPage = p),
      ),
    ],
    );
  }

  Widget _buildSortableHeader(String text) {
    final isMobile = !AppColors.isDesktopPlatform(context);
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
        const SizedBox(width: 4),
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
              Icon(LucideIcons.filter, size: 8.5, color: Color(0xFF94A3B8)),
              SizedBox(width: 2),
              Icon(LucideIcons.arrowUpDown, size: 8.5, color: Color(0xFF94A3B8)),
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
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: Color(0xFF64748B),
        letterSpacing: 0.2,
      ),
    );
  }
}

// ─── 1. RECORD BUSINESS EXPENSE MODAL (Image 5) ───────────────

class _RecordExpenseDialog extends StatefulWidget {
  final Future<void> Function(Map<String, dynamic> payload) onSubmit;

  const _RecordExpenseDialog({required this.onSubmit});

  @override
  State<_RecordExpenseDialog> createState() => _RecordExpenseDialogState();
}

class _RecordExpenseDialogState extends State<_RecordExpenseDialog> {
  String _category = 'Rent';
  String _gstRate = '0% Excluded';
  String _paymentMode = 'UPI';
  bool _gstExclusive = true;
  bool _itcEligible = false;
  bool _isCustomCategory = false;
  bool _isSubmitting = false;
  String? _errorText;

  final _customCatCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _payeeCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _refCtrl = TextEditingController();

  final List<String> _categories = <String>[
    'Rent',
    'Factory & Machinery',
    'Software & SaaS',
    'Freight & Logistics',
    'Marketing & Ads',
    'Legal & Audit',
    'Utilities',
    'Office Supplies',
    'Salaries',
    'Maintenance',
  ];

  @override
  void dispose() {
    _customCatCtrl.dispose();
    _descCtrl.dispose();
    _payeeCtrl.dispose();
    _amountCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  double get _gstPct {
    if (_gstRate.contains('5%')) return 0.05;
    if (_gstRate.contains('12%')) return 0.12;
    if (_gstRate.contains('18%')) return 0.18;
    if (_gstRate.contains('28%')) return 0.28;
    return 0.0;
  }

  int get _gstPercentInt => (_gstPct * 100).round();

  ({double subtotal, double gstAmount, double totalPaid, double itcClaimable})
      get _breakdown {
    final entered = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final pct = _gstPct;
    final double subtotal;
    final double gstAmount;
    final double totalPaid;
    if (_gstExclusive) {
      subtotal = entered;
      gstAmount = subtotal * pct;
      totalPaid = subtotal + gstAmount;
    } else {
      totalPaid = entered;
      subtotal = pct > 0 ? (entered / (1 + pct)) : entered;
      gstAmount = totalPaid - subtotal;
    }
    final itcClaimable = (_itcEligible && gstAmount > 0) ? gstAmount : 0.0;
    return (
      subtotal: subtotal,
      gstAmount: gstAmount,
      totalPaid: totalPaid,
      itcClaimable: itcClaimable,
    );
  }

  void _saveCustomCategory() {
    final custom = _customCatCtrl.text.trim();
    if (custom.isEmpty) return;
    setState(() {
      if (!_categories.contains(custom)) {
        _categories.insert(0, custom);
      }
      _category = custom;
      _isCustomCategory = false;
      _customCatCtrl.clear();
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final entered = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final desc = _descCtrl.text.trim();
    final payee = _payeeCtrl.text.trim();
    final selectedCat = _isCustomCategory && _customCatCtrl.text.trim().isNotEmpty
        ? _customCatCtrl.text.trim()
        : _category;
    if (entered <= 0) {
      setState(() => _errorText = 'Please enter a valid expense amount (> 0).');
      return;
    }
    if (desc.isEmpty) {
      setState(() => _errorText = 'Please enter an expense description.');
      return;
    }
    if (payee.isEmpty) {
      setState(() => _errorText = 'Please enter a payee or merchant profile.');
      return;
    }

    final calc = _breakdown;
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final payload = <String, dynamic>{
      'title': desc,
      'description': desc,
      'subcategory': desc,
      'category': selectedCat,
      'category_name': selectedCat,
      'amount': calc.totalPaid,
      'total_paid': calc.totalPaid,
      'total_amount': calc.totalPaid,
      'subtotal': calc.subtotal,
      'base_amount': calc.subtotal,
      'gst_amount': calc.gstAmount,
      'gst_rate': _gstRate,
      'gst_percentage': _gstPercentInt,
      'is_gst_exclusive': _gstExclusive,
      'itc_eligible': _itcEligible && calc.gstAmount > 0,
      'itc_claim': calc.itcClaimable,
      'date': dateStr,
      'payment_mode': _paymentMode,
      'payee': payee,
      'payee_name': payee,
      if (_refCtrl.text.trim().isNotEmpty) 'notes': _refCtrl.text.trim(),
      if (_refCtrl.text.trim().isNotEmpty) 'reference': _refCtrl.text.trim(),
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
    final screenWidth = MediaQuery.of(context).size.width;
    final isNarrow = screenWidth < 680;
    final maxHeight = MediaQuery.of(context).size.height * 0.9;

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Flexible(
              child: Text(
                'Expense Category *',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => setState(() => _isCustomCategory = !_isCustomCategory),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _isCustomCategory ? '+ Select Existing' : '+ Custom Category',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF6D28D9),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_isCustomCategory)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF5FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE9D5FF)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Unique Company Expense Category Name',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF6D28D9),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _buildField(
                        _customCatCtrl,
                        'e.g. Machinery Maintenance',
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _saveCustomCategory,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Save',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else ...[
          _buildDropdownContainer(
            value: _categories.contains(_category) ? _category : _categories.first,
            items: _categories,
            onChanged: (v) => setState(() => _category = v),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: const [
              'Factory & Machinery',
              'Software & SaaS',
              'Freight & Logistics',
              'Marketing & Ads',
              'Legal & Audit',
            ].map((cat) {
              final selected = _category == cat;
              return InkWell(
                onTap: () => setState(() => _category = cat),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: selected ? const Color(0xFFEDE9FE) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? const Color(0xFF7C3AED) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: selected ? const Color(0xFF6D28D9) : const Color(0xFF475569),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 14),
        const Text(
          'Subcategory / Expense Description *',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        _buildField(_descCtrl, 'Example : Office space rent or Annual software license'),
        const SizedBox(height: 14),
        const Text(
          'Payee / Merchant Profile *',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        _buildField(_payeeCtrl, 'Example : Property Landlord / AWS / Vendor'),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Payment Mode',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildDropdownContainer(
                    value: _paymentMode,
                    items: ['UPI', 'Net Banking', 'Credit Card', 'Debit Card', 'Cash'],
                    onChanged: (v) => setState(() => _paymentMode = v),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ref / UPI Reference',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildField(_refCtrl, 'e.g. UPI/12345678'),
                ],
              ),
            ),
          ],
        ),
      ],
    );

    final rightColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Expense Amount (₹) *',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF334155),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => setState(() => _gstExclusive = true),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _gstExclusive ? const Color(0xFF6D28D9) : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '+ GST (Exclusive)',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _gstExclusive ? Colors.white : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => setState(() => _gstExclusive = false),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: !_gstExclusive ? const Color(0xFF6D28D9) : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Incl. GST (Total)',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: !_gstExclusive ? Colors.white : const Color(0xFF64748B),
                          ),
                        ),
                      ),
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
            Expanded(
              child: _buildField(
                _amountCtrl,
                'e.g. 50000',
                isNumeric: true,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildDropdownContainer(
                value: _gstRate,
                items: ['0% Excluded', '5% GST', '12% GST', '18% GST', '28% GST'],
                onChanged: (v) => setState(() => _gstRate = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Input Tax Credit (ITC) Eligibility Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Input Tax Credit (ITC) Eligibility',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _itcEligible = false),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                        decoration: BoxDecoration(
                          color: !_itcEligible ? const Color(0xFFFEF2F2) : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: !_itcEligible
                                ? const Color(0xFFEF4444)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Text(
                          'Ineligible / Blocked (Sec 17(5))',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: !_itcEligible
                                ? const Color(0xFFB91C1C)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _itcEligible = true),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                        decoration: BoxDecoration(
                          color: _itcEligible ? const Color(0xFFECFDF5) : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _itcEligible
                                ? const Color(0xFF10B981)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Text(
                          '✓ Eligible for ITC Claim',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _itcEligible
                                ? const Color(0xFF047857)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _itcEligible
                    ? 'Requires valid GST Tax Invoice with business GSTIN. Offsets against output tax.'
                    : 'GST paid to vendor is absorbed as direct expense in P&L. No tax credit claimed.',
                style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // CALCULATION BREAKDOWN Card
        Builder(
          builder: (context) {
            final calc = _breakdown;
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF5FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE9D5FF)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CALCULATION BREAKDOWN',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: Color(0xFF6D28D9),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Base Subtotal (Expense):',
                          style: TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _formatIndianCurrency(calc.subtotal),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'GST ($_gstPercentInt%):',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '+${_formatIndianCurrency(calc.gstAmount)}',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: Color(0xFFE9D5FF)),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Total Amount Payable:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _formatIndianCurrency(calc.totalPaid),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF6D28D9),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'ITC Claimable:',
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          calc.itcClaimable > 0
                              ? '✓ ${_formatIndianCurrency(calc.itcClaimable)} (Eligible)'
                              : '₹0 (Blocked Sec 17(5))',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: calc.itcClaimable > 0
                                ? const Color(0xFF059669)
                                : const Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: isNarrow ? 500 : 820,
          constraints: BoxConstraints(
            maxWidth: isNarrow ? 520 : 840,
            maxHeight: maxHeight,
          ),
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
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Soft Lavender Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                decoration: const BoxDecoration(
                  color: Color(0xFFF5F3FF),
                  border: Border(bottom: BorderSide(color: Color(0xFFEDE9FE))),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDE9FE),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.receipt, size: 18, color: Color(0xFF6D28D9)),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Record Business Expense',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Track company operational expenditures, allocate unique categories, and manage GST ITC claims',
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x, size: 18, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isNarrow) ...[
                        leftColumn,
                        const SizedBox(height: 16),
                        rightColumn,
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 11, child: leftColumn),
                            const SizedBox(width: 24),
                            Expanded(flex: 10, child: rightColumn),
                          ],
                        ),
                      if (_errorText != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _errorText!,
                            style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C), fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                ),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Total Payable: ${_formatIndianCurrency(_breakdown.totalPaid)}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF6D28D9),
                        ),
                      ),
                    ),
                    const Spacer(),
                    OutlinedButton(
                      onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6D28D9),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text(
                        _isSubmitting ? 'Posting...' : 'Settle & Post Expense',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(
    TextEditingController ctrl,
    String hint, {
    bool isNumeric = false,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: ctrl,
        onChanged: onChanged,
        keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
        style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          filled: false,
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

// ─── 2. LODGE STAFF CLAIM MODAL (Image 4) ─────────────────────

class _LodgeStaffClaimDialog extends ConsumerStatefulWidget {
  final Future<void> Function(Map<String, dynamic> payload) onSubmit;

  const _LodgeStaffClaimDialog({required this.onSubmit});

  @override
  ConsumerState<_LodgeStaffClaimDialog> createState() =>
      _LodgeStaffClaimDialogState();
}

class _LodgeStaffClaimDialogState extends ConsumerState<_LodgeStaffClaimDialog> {
  final _employeeCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _dateCtrl = TextEditingController(
    text: () {
      final now = DateTime.now();
      return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    }(),
  );
  final _timeCtrl = TextEditingController(text: '09:35 AM');
  final _amountCtrl = TextEditingController();
  final _receiptCtrl = TextEditingController();
  StaffEmployeeModel? _selectedEmployee;
  bool _isSubmitting = false;
  String? _errorText;

  static const _sampleDescriptions = [
    'Travel & Taxi Fare',
    'Client Lunch & Refreshment',
    'Courier & Dispatches',
    'Hotel & Stay',
    'Office Supplies',
    'Fuel / Petrol Allowance',
    'Emergency Repairs',
  ];

  @override
  void dispose() {
    _employeeCtrl.dispose();
    _descCtrl.dispose();
    _dateCtrl.dispose();
    _timeCtrl.dispose();
    _amountCtrl.dispose();
    _receiptCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final employeeName = _employeeCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    if (employeeName.isEmpty) {
      setState(() => _errorText = 'Please select or enter an employee.');
      return;
    }
    if (desc.isEmpty) {
      setState(() => _errorText = 'Please enter an expense purpose.');
      return;
    }
    if (amt <= 0) {
      setState(() => _errorText = 'Please enter a valid claim amount (> 0).');
      return;
    }

    final rawDate = _dateCtrl.text.trim();
    String isoDate = rawDate;
    final slashMatch = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(rawDate);
    if (slashMatch != null) {
      isoDate =
          '${slashMatch.group(3)}-${slashMatch.group(2)}-${slashMatch.group(1)}';
    }

    final payload = <String, dynamic>{
      if (_selectedEmployee != null && _selectedEmployee!.id.isNotEmpty)
        'employee_id': _selectedEmployee!.id,
      'employee_name': employeeName,
      'employee': employeeName,
      'title': desc,
      'purpose': desc,
      'description': desc,
      'date': isoDate,
      'claim_date': isoDate,
      'time': _timeCtrl.text.trim(),
      'amount': amt,
      if (_receiptCtrl.text.trim().isNotEmpty)
        'receipt': _receiptCtrl.text.trim(),
      if (_receiptCtrl.text.trim().isNotEmpty)
        'notes': _receiptCtrl.text.trim(),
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
    final maxHeight = MediaQuery.of(context).size.height * 0.9;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 500,
          constraints: BoxConstraints(maxWidth: 520, maxHeight: maxHeight),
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
                // Header (Images 1 & 2)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Staff Reimbursement Claim',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Submit out-of-pocket business expenses paid by staff to be reviewed and reimbursed.',
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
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
                const SizedBox(height: 18),

                // Employee Profile Name * + real backend staff count
                Builder(
                  builder: (context) {
                    final employeesState = ref.watch(expensesStateProvider).employees;
                    final employees = employeesState.data;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Text(
                                'Employee Profile Name *',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              employeesState.isLoading
                                  ? 'Loading staff...'
                                  : '${employees.length} Staff Available',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6D28D9)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _buildField(_employeeCtrl, 'Select or type employee name...'),
                        const SizedBox(height: 8),
                        if (employees.isNotEmpty)
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('Staff:', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                              ...employees.map((emp) {
                                return InkWell(
                                  onTap: () => setState(() {
                                    _selectedEmployee = emp;
                                    _employeeCtrl.text = emp.name;
                                  }),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _selectedEmployee?.id == emp.id
                                          ? const Color(0xFFF3E8FF)
                                          : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _selectedEmployee?.id == emp.id
                                            ? const Color(0xFF7C3AED)
                                            : const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Text(
                                      emp.name,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          )
                        else if (employeesState.error != null)
                          Text(
                            employeesState.error!,
                            style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626)),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),

                // Out-of-pocket Description / Expense Purpose *
                const Text(
                  'Out-of-pocket Description / Expense Purpose *',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                ),
                const SizedBox(height: 6),
                _buildField(_descCtrl, 'e.g. Client visit taxi fare, team refreshments, emergency supplies'),
                const SizedBox(height: 10),
                const Text(
                  'COMMON SAMPLE DESCRIPTIONS (CLICK TO FILL):',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF64748B), letterSpacing: 0.4),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _sampleDescriptions.map((sample) {
                    return InkWell(
                      onTap: () => setState(() => _descCtrl.text = sample),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Text(sample, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Date & Time
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Date', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _buildIconField(_dateCtrl, '13/12/2026', LucideIcons.calendar),
                          const SizedBox(height: 4),
                          const Text('Past or today only (No future dates)', style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Time', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _buildIconField(_timeCtrl, '09:35 AM', LucideIcons.clock),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Claim Amount (INR)
                const Text('Claim Amount (INR)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                _buildField(_amountCtrl, 'e.g. 1500', isNumeric: true),
                const SizedBox(height: 16),

                // Receipt / Reference #1 (Optional)
                const Text('Receipt / Reference #1 (Optional)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _receiptCtrl,
                          style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
                          decoration: const InputDecoration(
                            hintText: 'e.g. UPI Ref No, Bank Txn ID, Receipt No.,',
                            hintStyle: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                          ),
                        ),
                      ),
                      Container(
                        width: 36,
                        height: 36,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(LucideIcons.plus, size: 16, color: Color(0xFF475569)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // + Add Another Receipt / Proof
                Container(
                  width: double.infinity,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFC084FC)),
                  ),
                  child: const Center(
                    child: Text(
                      '+ Add Another Receipt / Proof',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_errorText != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _errorText!,
                      style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C), fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Submit Reimbursement Claim
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6D28D9),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(
                      _isSubmitting ? 'Submitting...' : 'Submit Reimbursement Claim',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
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

  Widget _buildField(
    TextEditingController ctrl,
    String hint, {
    bool isNumeric = false,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: ctrl,
        onChanged: onChanged,
        keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
        style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          filled: false,
          isDense: true,
        ),
      ),
    );
  }

  Widget _buildIconField(TextEditingController ctrl, String hint, IconData icon) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: ctrl,
        style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          suffixIcon: Icon(icon, size: 15, color: const Color(0xFF64748B)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          filled: false,
          isDense: true,
        ),
      ),
    );
  }
}

// ─── 3. ADD RECURRING SUBSCRIPTION MODAL (Image 3) ────────────

class _AddRecurringSubscriptionDialog extends StatefulWidget {
  final RecurringExpenseModel? initialSubscription;
  final Future<void> Function(Map<String, dynamic> payload) onSubmit;

  const _AddRecurringSubscriptionDialog({
    this.initialSubscription,
    required this.onSubmit,
  });

  @override
  State<_AddRecurringSubscriptionDialog> createState() =>
      _AddRecurringSubscriptionDialogState();
}

class _AddRecurringSubscriptionDialogState
    extends State<_AddRecurringSubscriptionDialog> {
  final _nameCtrl = TextEditingController();
  final _vendorCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _dateCtrl = TextEditingController(
    text: () {
      final now = DateTime.now();
      return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    }(),
  );

  String _category = 'Rent';
  String _frequency = 'Monthly';
  String _autoPost = 'Active (Auto-Create)';
  String _status = 'Active';
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSubscription;
    if (initial != null) {
      _nameCtrl.text = initial.title;
      _vendorCtrl.text = initial.vendor;
      _amountCtrl.text = initial.amount.toStringAsFixed(0);
      if (initial.nextDueDate.isNotEmpty) {
        _dateCtrl.text = initial.nextDueDate;
      }
      if (initial.category.isNotEmpty) _category = initial.category;
      if (initial.frequency.isNotEmpty) {
        _frequency = initial.frequency[0].toUpperCase() +
            initial.frequency.substring(1).toLowerCase();
      }
      if (initial.status.toLowerCase() == 'paused') {
        _status = 'Paused';
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _vendorCtrl.dispose();
    _amountCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final name = _nameCtrl.text.trim();
    final vendor = _vendorCtrl.text.trim();
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    if (name.isEmpty) {
      setState(() => _errorText = 'Please enter a subscription name.');
      return;
    }
    if (amt <= 0) {
      setState(() => _errorText = 'Please enter a valid amount (> 0).');
      return;
    }

    final payload = <String, dynamic>{
      'subscription_name': name,
      if (vendor.isNotEmpty) 'payee_name': vendor,
      'category_name': _category,
      'expense_amount': amt,
      'amount': amt,
      'recurring_type': _frequency,
      'next_due_date': _dateCtrl.text.trim(),
      'auto_create': _autoPost.toLowerCase().contains('active')
          ? 'Active'
          : 'Manual',
      'recurring_status': _status,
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
                // Header (Image 3)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Add Recurring Subscription',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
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
                const SizedBox(height: 18),

                // Subscription Name
                const Text('Subscription Name', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                _buildField(_nameCtrl, 'e.g. AWS Cloud Server'),
                const SizedBox(height: 16),

                // Vendor Name
                const Text('Vendor Name', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                _buildField(_vendorCtrl, 'e.g. Amazon Web Services'),
                const SizedBox(height: 16),

                // Category & Amount (INR) *
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Category', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _buildDropdownContainer(
                            value: _category,
                            items: ['Rent', 'Utilities', 'Software / SaaS', 'Office Expenses', 'Marketing', 'Travel', 'Maintenance'],
                            onChanged: (v) => setState(() => _category = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Amount (INR) *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _buildField(_amountCtrl, 'e.g. 5000', isNumeric: true),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Frequency & Next Due Date
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Frequency', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _buildDropdownContainer(
                            value: _frequency,
                            items: ['Monthly', 'Quarterly', 'Yearly', 'Weekly'],
                            onChanged: (v) => setState(() => _frequency = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Next Due Date', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: TextField(
                              controller: _dateCtrl,
                              style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
                              decoration: const InputDecoration(
                                suffixIcon: Icon(LucideIcons.calendar, size: 15, color: Color(0xFF64748B)),
                                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                errorBorder: InputBorder.none,
                                focusedErrorBorder: InputBorder.none,
                                filled: false,
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Auto-Post & Status
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Auto-Post', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _buildDropdownContainer(
                            value: _autoPost,
                            items: ['Active (Auto-Create)', 'Manual Review'],
                            onChanged: (v) => setState(() => _autoPost = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Status', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _buildDropdownContainer(
                            value: _status,
                            items: ['Active', 'Paused', 'Cancelled'],
                            onChanged: (v) => setState(() => _status = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_errorText != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _errorText!,
                      style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C), fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Create/Update Subscription button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF64748B),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(
                      _isSubmitting
                          ? 'Saving...'
                          : (widget.initialSubscription != null
                              ? 'Update Subscription'
                              : 'Create Subscription'),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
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

  Widget _buildField(
    TextEditingController ctrl,
    String hint, {
    bool isNumeric = false,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: ctrl,
        onChanged: onChanged,
        keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
        style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          filled: false,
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

// ─── 4. SET TEAM BUDGET MODAL (Image 7) ───────────────────────

class _SetTeamBudgetDialog extends ConsumerStatefulWidget {
  final ExpenseBudgetModel? initialBudget;
  final Future<void> Function(Map<String, dynamic> payload) onSubmit;

  const _SetTeamBudgetDialog({this.initialBudget, required this.onSubmit});

  @override
  ConsumerState<_SetTeamBudgetDialog> createState() =>
      _SetTeamBudgetDialogState();
}

class _SetTeamBudgetDialogState extends ConsumerState<_SetTeamBudgetDialog> {
  late final TextEditingController _teamNameCtrl;
  late final TextEditingController _budgetCtrl;
  late final TextEditingController _customMemberCtrl;
  late String _selectedMonth;
  late bool _carryForward;
  final List<BudgetTeamMemberModel> _members = [];
  bool _showMemberPicker = false;
  bool _isSubmitting = false;
  String? _errorText;

  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  List<String> get _monthOptions {
    final now = DateTime.now();
    final set = <String>{
      for (int i = -1; i <= 3; i++) ...() {
        final d = DateTime(now.year, now.month + i, 1);
        return ['${_monthNames[d.month - 1]} ${d.year}'];
      }(),
      if (widget.initialBudget != null &&
          widget.initialBudget!.budgetMonth.trim().isNotEmpty)
        widget.initialBudget!.budgetMonth.trim(),
    };
    return set.toList();
  }

  @override
  void initState() {
    super.initState();
    final b = widget.initialBudget;
    final now = DateTime.now();
    final defaultMonth = '${_monthNames[now.month - 1]} ${now.year}';
    _teamNameCtrl = TextEditingController(text: b?.categoryGroup ?? '');
    _budgetCtrl = TextEditingController(
      text: b != null && b.monthlyBudget > 0
          ? (b.monthlyBudget % 1 == 0
              ? b.monthlyBudget.toInt().toString()
              : b.monthlyBudget.toStringAsFixed(2))
          : '',
    );
    _customMemberCtrl = TextEditingController();
    _selectedMonth = (b != null && b.budgetMonth.trim().isNotEmpty)
        ? b.budgetMonth.trim()
        : defaultMonth;
    _carryForward = b?.carryForward ?? true;
    if (b != null && b.members.isNotEmpty) {
      _members.addAll(b.members);
    }
  }

  @override
  void dispose() {
    _teamNameCtrl.dispose();
    _budgetCtrl.dispose();
    _customMemberCtrl.dispose();
    super.dispose();
  }

  void _addEmployeeMember(StaffEmployeeModel emp) {
    final alreadyAdded = _members.any(
      (m) =>
          (emp.id.isNotEmpty && m.employeeId == emp.id) ||
          m.name.toLowerCase() == emp.name.toLowerCase(),
    );
    if (alreadyAdded) {
      setState(() => _showMemberPicker = false);
      return;
    }
    setState(() {
      _members.add(
        BudgetTeamMemberModel(
          employeeId: emp.id,
          name: emp.name,
        ),
      );
      _showMemberPicker = false;
    });
  }

  void _addCustomMember() {
    final name = _customMemberCtrl.text.trim();
    if (name.isEmpty) return;
    if (_members.any((m) => m.name.toLowerCase() == name.toLowerCase())) {
      _customMemberCtrl.clear();
      return;
    }
    setState(() {
      _members.add(BudgetTeamMemberModel(name: name));
      _customMemberCtrl.clear();
      _showMemberPicker = false;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final teamName = _teamNameCtrl.text.trim();
    final budget = double.tryParse(_budgetCtrl.text.trim()) ?? 0.0;
    if (teamName.isEmpty) {
      setState(() => _errorText = 'Please enter a category or department name.');
      return;
    }
    if (budget <= 0) {
      setState(() => _errorText = 'Please enter a valid budget amount (> 0).');
      return;
    }

    final perMemberQuota = _members.isEmpty
        ? 0.0
        : double.parse((budget / _members.length).toStringAsFixed(4));

    final payload = <String, dynamic>{
      'category': teamName,
      'category_name': teamName,
      'limit_amount': budget,
      'budget_limit': budget,
      'amount': budget,
      'budget_month': _selectedMonth,
      'period': 'monthly',
      'carry_forward': _carryForward,
      if (_members.isNotEmpty)
        'team_members':
            _members.map((m) => m.toJson(overrideQuota: perMemberQuota)).toList(),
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
    final maxHeight = MediaQuery.of(context).size.height * 0.9;
    final employeesState = ref.watch(
      expensesStateProvider.select((s) => s.employees),
    );
    final budgetNum = double.tryParse(_budgetCtrl.text.trim()) ?? 0.0;
    final carried = widget.initialBudget?.carriedForward ?? 0.0;
    final effective = budgetNum + carried;
    final spent = widget.initialBudget?.actualSpent ?? 0.0;
    final remaining = (effective - spent).clamp(0.0, double.infinity);
    final perMemberQuota =
        _members.isNotEmpty && budgetNum > 0 ? budgetNum / _members.length : 0.0;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 520,
          constraints: BoxConstraints(maxWidth: 540, maxHeight: maxHeight),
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
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.initialBudget != null
                                ? 'Edit Budget Limit'
                                : 'Set Budget Limit',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Configure department allocations, auto-carry forward, and team member quotas.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(16),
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
                const SizedBox(height: 18),

                // Category Group / Department Name *
                const Text(
                  'Department / Category Group Name *',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 6),
                _buildField(_teamNameCtrl, 'e.g. developer team, HR Team'),
                const SizedBox(height: 14),

                // Budget Month + Monthly Budget (INR)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Budget Month',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _monthOptions.contains(_selectedMonth)
                                    ? _selectedMonth
                                    : _monthOptions.first,
                                isExpanded: true,
                                icon: const Icon(
                                  LucideIcons.chevronDown,
                                  size: 15,
                                  color: Color(0xFF64748B),
                                ),
                                items: _monthOptions
                                    .map(
                                      (m) => DropdownMenuItem(
                                        value: m,
                                        child: Text(
                                          m,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _selectedMonth = v);
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Monthly Budget (INR) *',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          _buildField(
                            _budgetCtrl,
                            'e.g. 10000',
                            isNumeric: true,
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Auto Carry-Forward toggle
                Container(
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
                          children: const [
                            Text(
                              'Auto Carry-Forward Unused Balance',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Roll remaining limit forward into next month effective budget.',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _carryForward,
                        activeTrackColor: const Color(0xFF7C3AED),
                        onChanged: (v) => setState(() => _carryForward = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Live Effective & Remaining Balance Preview
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F3FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFDDD6FE)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'EFFECTIVE LIMIT',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6D28D9),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatIndianCurrency(effective),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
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
                              'REMAINING BALANCE',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF059669),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatIndianCurrency(remaining),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_members.isNotEmpty)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'PER MEMBER QUOTA',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _formatIndianCurrency(perMemberQuota),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF7C3AED),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Team Members & Quotas
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Team Members (${_members.length})',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF334155),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        ref
                            .read(expensesStateProvider.notifier)
                            .ensureEmployeesLoaded();
                        setState(() => _showMemberPicker = !_showMemberPicker);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3E8FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _showMemberPicker
                                  ? LucideIcons.chevronUp
                                  : LucideIcons.plus,
                              size: 12,
                              color: const Color(0xFF7C3AED),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _showMemberPicker ? 'Close Picker' : 'Add Member',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF7C3AED),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                if (_showMemberPicker) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (employeesState.isLoading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              'Loading staff list...',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          )
                        else if (employeesState.data.isNotEmpty) ...[
                          const Text(
                            'Select employee from directory:',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: employeesState.data.map((emp) {
                              final selected = _members.any(
                                (m) =>
                                    (emp.id.isNotEmpty &&
                                        m.employeeId == emp.id) ||
                                    m.name.toLowerCase() ==
                                        emp.name.toLowerCase(),
                              );
                              return InkWell(
                                onTap: () => _addEmployeeMember(emp),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFFEDE9FE)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: selected
                                          ? const Color(0xFF7C3AED)
                                          : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Text(
                                    emp.name,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: selected
                                          ? const Color(0xFF6D28D9)
                                          : const Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: _buildField(
                                _customMemberCtrl,
                                'Or type team member name',
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 44,
                              child: ElevatedButton(
                                onPressed: _addCustomMember,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF7C3AED),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text(
                                  'Add',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                if (_members.isEmpty)
                  const Text(
                    'No team members assigned yet. Click "+ Add Member" to split budget quotas across staff.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF64748B),
                    ),
                  )
                else
                  Column(
                    children: List.generate(_members.length, (idx) {
                      final m = _members[idx];
                      final displayQuota = perMemberQuota > 0
                          ? perMemberQuota
                          : (m.allocatedBudget > 0
                              ? m.allocatedBudget
                              : m.quota);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: const Color(0xFFEDE9FE),
                              child: Text(
                                m.name.isNotEmpty
                                    ? m.name[0].toUpperCase()
                                    : 'M',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF6D28D9),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.name,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    'Quota: ${_formatIndianCurrency(displayQuota)} • Spent: ${_formatIndianCurrency(m.spent)}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            InkWell(
                              onTap: () =>
                                  setState(() => _members.removeAt(idx)),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(
                                  LucideIcons.x,
                                  size: 14,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                const SizedBox(height: 20),

                // Error & Submit Button
                if (_errorText != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _errorText!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFB91C1C),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFBE185D),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      _isSubmitting
                          ? 'Saving...'
                          : (widget.initialBudget != null
                              ? 'Update Budget Limit'
                              : 'Set Budget Limit'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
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

  Widget _buildField(
    TextEditingController ctrl,
    String hint, {
    bool isNumeric = false,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: ctrl,
        onChanged: onChanged,
        keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
        style: const TextStyle(
          fontSize: 13,
          color: Color(0xFF0F172A),
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          filled: false,
          isDense: true,
        ),
      ),
    );
  }
}

// ─── 5. RECORD SPENDING DIALOG ────────────────────────────────

class _RecordSpendingDialog extends ConsumerStatefulWidget {
  final BudgetRecordItem budget;
  final Future<void> Function(Map<String, dynamic> payload, double amount)
      onSubmit;

  const _RecordSpendingDialog({
    required this.budget,
    required this.onSubmit,
  });

  @override
  ConsumerState<_RecordSpendingDialog> createState() =>
      _RecordSpendingDialogState();
}

class _RecordSpendingDialogState extends ConsumerState<_RecordSpendingDialog> {
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _selectedMember = '-- Choose Member --';
  String _paymentMode = 'UPI / Net Banking';
  DateTime _selectedDate = DateTime.now();
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    if (amt <= 0) {
      setState(() => _errorText = 'Please enter a valid spending amount (> 0).');
      return;
    }
    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final desc = _descCtrl.text.trim().isNotEmpty
        ? _descCtrl.text.trim()
        : '${widget.budget.categoryGroup} operational expense';

    final payload = <String, dynamic>{
      'title': desc,
      'description': desc,
      'category': widget.budget.categoryGroup,
      'amount': amt,
      'date': dateStr,
      'payment_mode': _paymentMode,
      if (_selectedMember != '-- Choose Member --') 'payee': _selectedMember,
    };

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    try {
      await widget.onSubmit(payload, amt);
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
    final dateStr =
        '${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}';

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 520,
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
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
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.receipt, color: Colors.white, size: 18),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Record Department Expense',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Log verified spend, assign to member quota, and attach bill receipt.',
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x, size: 18, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                            const Text('DEPARTMENT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                            const SizedBox(height: 3),
                            Text(widget.budget.categoryGroup, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF6D28D9))),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('BUDGET MONTH', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                            const SizedBox(height: 3),
                            Text(widget.budget.budgetMonth, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('AVAILABLE LIMIT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                            const SizedBox(height: 3),
                            Text(_formatIndianCurrency(widget.budget.remainingBudget), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Department / Category', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          Container(
                            height: 42,
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text(widget.budget.categoryGroup, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Expense Date *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _selectedDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2030),
                              );
                              if (picked != null) setState(() => _selectedDate = picked);
                            },
                            child: Container(
                              height: 42,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(dateStr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                  const Icon(LucideIcons.calendar, size: 15, color: Color(0xFF64748B)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Select Team Member *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          Container(
                            height: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: Builder(
                                builder: (context) {
                                  final employees = ref
                                      .watch(expensesStateProvider)
                                      .employees
                                      .data;
                                  final items = <String>[
                                    '-- Choose Member --',
                                    ...employees
                                        .map((e) => e.name)
                                        .where((n) => n.isNotEmpty),
                                  ];
                                  final currentValue = items.contains(_selectedMember)
                                      ? _selectedMember
                                      : '-- Choose Member --';
                                  return DropdownButton<String>(
                                    value: currentValue,
                                    isExpanded: true,
                                    items: items
                                        .map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 12.5))))
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) setState(() => _selectedMember = v);
                                    },
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Amount Spent (₹) *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 42,
                            child: TextField(
                              controller: _amountCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText: 'e.g. 1500',
                                hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Payment Account / Mode', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          Container(
                            height: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _paymentMode,
                                isExpanded: true,
                                items: const ['UPI / Net Banking', 'Cash', 'Credit Card']
                                    .map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF059669)))))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _paymentMode = v);
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Expense Description', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 42,
                            child: TextField(
                              controller: _descCtrl,
                              decoration: InputDecoration(
                                hintText: 'e.g. Printer cartridges, snacks',
                                hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Attach Bill / Receipt Proof (Optional)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: const Column(
                    children: [
                      Icon(LucideIcons.paperclip, size: 18, color: Color(0xFF64748B)),
                      SizedBox(height: 6),
                      Text('Click to upload bill or voucher receipt', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                      SizedBox(height: 2),
                      Text('Supported formats: JPG, PNG, WEBP, PDF (Max 10 MB)', style: TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8))),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_errorText != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _errorText!,
                      style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C), fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('← Return Back', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: !_isSubmitting && (double.tryParse(_amountCtrl.text.trim()) ?? 0.0) > 0 ? _submit : null,
                        icon: const Icon(LucideIcons.checkCircle, size: 16),
                        label: Text(
                          _isSubmitting ? 'Recording...' : 'Confirm & Record Expense',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          disabledBackgroundColor: const Color(0xFF94A3B8),
                          foregroundColor: Colors.white,
                          disabledForegroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
    );
  }
}

// ─── MOBILE TAB HELPER DATA ───────────────────────────────────

class _ExpensesTabItem {
  final String label;
  final IconData icon;
  const _ExpensesTabItem(this.label, this.icon);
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

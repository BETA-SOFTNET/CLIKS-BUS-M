import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pagination_controls.dart';
import '../hr_payroll/models/hr_payroll_models.dart';
import '../hr_payroll/providers/hr_payroll_state_provider.dart';
import '../hr_staff/models/hr_staff_models.dart';
import '../hr_staff/providers/hr_staff_state_provider.dart';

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

class _MonthOption {
  final String label;
  final String apiValue; // '' = All Months, or 'YYYY-MM'

  const _MonthOption(this.label, this.apiValue);
}

// ─── MAIN PAYROLL PAGE ────────────────────────────────────────

class PayrollPage extends ConsumerStatefulWidget {
  const PayrollPage({super.key});

  @override
  ConsumerState<PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends ConsumerState<PayrollPage> {
  int _activeTab = 0;
  int _registerPage = 0;
  int _structuresPage = 0;
  int _compliancePage = 0;
  int _loansPage = 0;
  int _advancesPage = 0;
  final TextEditingController _searchCtrl = TextEditingController();

  static const List<_MonthOption> _monthOptions = [
    _MonthOption('All Months (Show All)', ''),
    _MonthOption('January 2026', '2026-01'),
    _MonthOption('February 2026', '2026-02'),
    _MonthOption('March 2026', '2026-03'),
    _MonthOption('April 2026', '2026-04'),
    _MonthOption('May 2026', '2026-05'),
    _MonthOption('June 2026', '2026-06'),
    _MonthOption('July 2026', '2026-07'),
    _MonthOption('August 2026', '2026-08'),
    _MonthOption('September 2026', '2026-09'),
    _MonthOption('October 2026', '2026-10'),
    _MonthOption('November 2026', '2026-11'),
    _MonthOption('December 2026', '2026-12'),
    _MonthOption('January 2027', '2027-01'),
    _MonthOption('February 2027', '2027-02'),
    _MonthOption('March 2027', '2027-03'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(hrStaffStateProvider.notifier).initializeIfNeeded();
      ref.read(hrPayrollStateProvider.notifier).initializeIfNeeded();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<HrStaffEmployeeModel> get _employees =>
      ref.read(hrStaffStateProvider).employees.data;

  List<HrPayrollRecord> _filterPayroll(List<HrPayrollRecord> records) {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return records;
    return records.where((p) {
      return p.employeeName.toLowerCase().contains(q) ||
          p.employeeId.toLowerCase().contains(q) ||
          p.payslipRef.toLowerCase().contains(q) ||
          p.bankName.toLowerCase().contains(q) ||
          p.maskedBankAccount.toLowerCase().contains(q) ||
          p.month.toLowerCase().contains(q);
    }).toList();
  }

  String _formatInr(num amount) {
    final isNeg = amount < 0;
    final intVal = amount.abs().round();
    final str = intVal.toString();
    if (str.length <= 3) return '${isNeg ? '-' : ''}$str';
    final lastThree = str.substring(str.length - 3);
    final rest = str.substring(0, str.length - 3);
    final buf = StringBuffer();
    for (int i = 0; i < rest.length; i++) {
      if (i > 0 && (rest.length - i) % 2 == 0) {
        buf.write(',');
      }
      buf.write(rest[i]);
    }
    return '${isNeg ? '-' : ''}$buf,$lastThree';
  }

  void _showSnack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _openGrantLoanDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _GrantEmployeeLoanDialog(
        employees: _employees,
        onGrantLoan: (emp, amount, emiMonths, interestRate) async {
          final loan = await ref.read(hrPayrollStateProvider.notifier).allocateLoan(
                employeeId: emp.id,
                employeeName: emp.name,
                amount: amount,
                emiMonths: emiMonths,
                interestRate: interestRate,
              );
          if (mounted) {
            setState(() => _activeTab = 3);
            _showSnack(
              'Loan #${loan.id} (₹${_formatInr(loan.amount)}, EMI ₹${_formatInr(loan.emiAmount)}/mo) allocated to ${emp.name}.',
              const Color(0xFF059669),
            );
          }
        },
      ),
    );
  }

  void _openDisburseSalaryAdvanceDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _DisburseSalaryAdvanceDialog(
        employees: _employees,
        onDisburse: (emp, amount, reason, recoveryMonth) async {
          final adv = await ref.read(hrPayrollStateProvider.notifier).disburseAdvance(
                employeeId: emp.id,
                employeeName: emp.name,
                amount: amount,
                reason: reason,
                recoveryMonth: recoveryMonth,
              );
          if (mounted) {
            setState(() => _activeTab = 4);
            _showSnack(
              'Salary advance #${adv.id} of ₹${_formatInr(adv.amount)} recorded for ${emp.name}.',
              const Color(0xFFD97706),
            );
          }
        },
      ),
    );
  }

  void _openProcessPayrollDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _ProcessMonthlyPayrollDialog(
        employees: _employees,
        initialMonth: ref.read(hrPayrollStateProvider).selectedMonth.isNotEmpty
            ? ref.read(hrPayrollStateProvider).selectedMonth
            : _defaultMonthValue(),
        onProcess: (monthApi, selectedEmployees, includeAttendance) async {
          final result = await ref.read(hrPayrollStateProvider.notifier).processPayroll(
                month: monthApi,
                employeeIds: selectedEmployees.map((e) => e.id).toList(),
                includeAttendance: includeAttendance,
              );
          if (mounted) {
            setState(() => _activeTab = 0);
            _showSnack(
              'Processed ${result.processedCount} payroll record(s) for $monthApi.',
              const Color(0xFF059669),
            );
          }
        },
      ),
    );
  }

  String _defaultMonthValue() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  void _openPayslipDetailsDialog(HrPayrollRecord record) {
    final staffMatch = _employees.where((e) => e.id == record.employeeId || e.name == record.employeeName).firstOrNull;
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _PayslipDetailsDialog(
        record: record,
        pan: staffMatch?.maskedPan ?? 'Not provided',
        uan: (staffMatch?.pfNumber.isNotEmpty ?? false)
            ? staffMatch!.pfNumber
            : 'Not provided',
        onRelease: () {
          Navigator.of(ctx).pop();
          _openReleaseSalaryDialog(record);
        },
        onEdit: () {
          Navigator.of(ctx).pop();
          _openEditPayslipDialog(record);
        },
        onDelete: () async {
          if (record.isPaid) {
            _showSnack('Paid payroll records cannot be deleted.', const Color(0xFFDC2626));
            return;
          }
          try {
            await ref.read(hrPayrollStateProvider.notifier).deletePayroll(record);
            if (ctx.mounted) Navigator.of(ctx).pop();
            _showSnack('Payroll record "${record.payslipRef}" deleted.', const Color(0xFFDC2626));
          } catch (e) {
            _showSnack('Failed to delete payroll: $e', const Color(0xFFDC2626));
          }
        },
      ),
    );
  }

  void _openReleaseSalaryDialog(HrPayrollRecord record) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _ReleaseSalaryDialog(
        record: record,
        onRelease: (mode, date, refNo) async {
          await ref.read(hrPayrollStateProvider.notifier).releaseSalary(
                record: record,
                paymentMode: mode,
                paymentDate: date,
                referenceNo: refNo,
              );
          if (mounted) {
            _showSnack(
              'Salary released for ${record.employeeName} (Ref: $refNo).',
              const Color(0xFF059669),
            );
          }
        },
      ),
    );
  }

  void _openEditPayslipDialog(HrPayrollRecord record) {
    if (record.isPaid) {
      _showSnack('Paid payroll records cannot be edited.', const Color(0xFFDC2626));
      return;
    }
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => _EditPayslipDialog(
        record: record,
        onSave: (bonus, deductions) async {
          await ref.read(hrPayrollStateProvider.notifier).updatePayroll(
                record: record,
                bonus: bonus,
                deductions: deductions,
              );
          if (mounted) {
            _showSnack(
              'Payroll record "${record.payslipRef}" updated.',
              const Color(0xFF2563EB),
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(hrStaffStateProvider);
    final payrollState = ref.watch(hrPayrollStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 900;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          isMobile ? 14 : 24,
          isMobile ? 8 : 20,
          isMobile ? 14 : 24,
          isMobile ? 120 : 40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isMobile) ...[
              _buildMobileHeroSummary(payrollState),
              const SizedBox(height: 12),
              _buildMobileTabNav(),
              const SizedBox(height: 14),
            ] else ...[
              _buildTopHeader(isMobile),
              const SizedBox(height: 20),
              _buildMetricCards(isMobile, payrollState),
              const SizedBox(height: 20),
              _buildTabBar(isMobile),
              const SizedBox(height: 18),
            ],
            if (_activeTab == 0) _buildRegisterContent(isMobile, payrollState),
            if (_activeTab == 1) _buildStructuresContent(isMobile),
            if (_activeTab == 2) _buildComplianceContent(isMobile, payrollState),
            if (_activeTab == 3) _buildLoansContent(isMobile, payrollState),
            if (_activeTab == 4) _buildSalaryAdvancesContent(isMobile, payrollState),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 1. TOP HEADER
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTopHeader(bool isMobile) {
    final titleSection = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFE11D48),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Center(
            child: Icon(
              LucideIcons.creditCard,
              color: Colors.white,
              size: 22,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Workforce Payroll Engine',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Manage monthly earnings structures, HRA allowances, EPF/ESI statutory compliance filings, TDS calculations, loans EMIs, and auto payouts.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF64748B),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final actionButtons = Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: isMobile ? WrapAlignment.start : WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildHeaderActionButton(
          label: 'Allocate Employee Loan',
          icon: LucideIcons.slidersHorizontal,
          color: const Color(0xFF059669),
          borderColor: const Color(0xFF10B981),
          bgColor: Colors.white,
          onPressed: _openGrantLoanDialog,
        ),
        _buildHeaderActionButton(
          label: 'Disburse Salary Advance',
          icon: LucideIcons.zap,
          color: const Color(0xFFD97706),
          borderColor: const Color(0xFFF59E0B),
          bgColor: Colors.white,
          onPressed: _openDisburseSalaryAdvanceDialog,
        ),
        ElevatedButton.icon(
          onPressed: _openProcessPayrollDialog,
          icon: const Icon(LucideIcons.plus, size: 15),
          label: const Text(
            'Process Monthly Payroll',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.1,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFE11D48),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleSection,
          const SizedBox(height: 14),
          actionButtons,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleSection),
        const SizedBox(width: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: actionButtons,
        ),
      ],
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
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 14, color: color),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: bgColor,
        side: BorderSide(color: borderColor.withValues(alpha: 0.45)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 2. FIVE METRIC STAT CARDS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMetricCards(bool isMobile, HrPayrollState payrollState) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final card1 = _buildSingleMetricCard(
          accentColor: const Color(0xFFF43F5E),
          iconBadge: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Icon(
                LucideIcons.creditCard,
                size: 18,
                color: Color(0xFFE11D48),
              ),
            ),
          ),
          mainValue: '₹${_formatInr(payrollState.totalMonthlyExpense)}',
          subLabel: 'MONTHLY SALARY EXPENSE',
        );

        final card2 = _buildSingleMetricCard(
          accentColor: const Color(0xFF10B981),
          iconBadge: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Icon(
                LucideIcons.shieldCheck,
                size: 18,
                color: Color(0xFF059669),
              ),
            ),
          ),
          mainValue: '₹${_formatInr(payrollState.totalCompliancePfEsi)}',
          subLabel: 'COMPLIANCE PF / ESI',
        );

        final card3 = _buildSingleMetricCard(
          accentColor: const Color(0xFF3B82F6),
          iconBadge: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Icon(
                LucideIcons.slidersHorizontal,
                size: 18,
                color: Color(0xFF2563EB),
              ),
            ),
          ),
          mainValue: '₹${_formatInr(payrollState.totalLoansOutstanding)}',
          subLabel: 'OUTSTANDING LOANS',
        );

        final card4 = _buildSingleMetricCard(
          accentColor: const Color(0xFFF59E0B),
          iconBadge: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Icon(
                LucideIcons.zap,
                size: 18,
                color: Color(0xFFD97706),
              ),
            ),
          ),
          mainValue: '₹${_formatInr(payrollState.totalAdvancesDisbursed)}',
          subLabel: 'TOTAL ADVANCES DISBURSED',
        );

        final card5 = _buildSingleMetricCard(
          accentColor: const Color(0xFF8B5CF6),
          iconBadge: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFF5F3FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Icon(
                LucideIcons.fileText,
                size: 18,
                color: Color(0xFF7C3AED),
              ),
            ),
          ),
          mainValue: '${payrollState.generatedPayslipsCount}',
          subValue: 'Generated',
          subLabel: 'TOTAL PAYSLIPS',
        );

        if (constraints.maxWidth >= 1050) {
          return Row(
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
        } else if (constraints.maxWidth >= 650) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: card1),
                  const SizedBox(width: 12),
                  Expanded(child: card2),
                  const SizedBox(width: 12),
                  Expanded(child: card3),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: card4),
                  const SizedBox(width: 12),
                  Expanded(child: card5),
                ],
              ),
            ],
          );
        } else {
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
            ],
          );
        }
      },
    );
  }

  Widget _buildSingleMetricCard({
    required Color accentColor,
    required Widget iconBadge,
    required String mainValue,
    String? subValue,
    required String subLabel,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(height: 3.5, color: accentColor),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                iconBadge,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (subValue != null && subValue.isNotEmpty)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(
                              child: Text(
                                mainValue,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              subValue,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        )
                      else
                        Text(
                          mainValue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                            letterSpacing: -0.3,
                          ),
                        ),
                      const SizedBox(height: 3),
                      Text(
                        subLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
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
  // 3. FIVE TAB NAVIGATION BAR
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMobileHeroSummary(HrPayrollState payrollState) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.heroGradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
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
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  LucideIcons.wallet,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Workforce Payroll Engine',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.92),
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFF4ADE80),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      payrollState.branchScope.isNotEmpty
                          ? payrollState.branchScope
                          : 'All Showrooms',
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildPayrollHeroActionButton(
                label: 'Process Monthly Payroll',
                icon: LucideIcons.plus,
                onPressed: _openProcessPayrollDialog,
                isPrimary: true,
              ),
              _buildPayrollHeroActionButton(
                label: 'Disburse Advance',
                icon: LucideIcons.zap,
                onPressed: _openDisburseSalaryAdvanceDialog,
                isPrimary: false,
              ),
              _buildPayrollHeroActionButton(
                label: 'Allocate Loan',
                icon: LucideIcons.slidersHorizontal,
                onPressed: _openGrantLoanDialog,
                isPrimary: false,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildPayrollHeroKpiChip(
                  'MONTHLY EXPENSE',
                  '₹${_formatInr(payrollState.totalMonthlyExpense)}',
                ),
                const SizedBox(width: 8),
                _buildPayrollHeroKpiChip(
                  'COMPLIANCE PF/ESI',
                  '₹${_formatInr(payrollState.totalCompliancePfEsi)}',
                ),
                const SizedBox(width: 8),
                _buildPayrollHeroKpiChip(
                  'OUTSTANDING LOANS',
                  '₹${_formatInr(payrollState.totalLoansOutstanding)}',
                ),
                const SizedBox(width: 8),
                _buildPayrollHeroKpiChip(
                  'SALARY ADVANCES',
                  '₹${_formatInr(payrollState.totalAdvancesDisbursed)}',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPayrollHeroActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    required bool isPrimary,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: isPrimary
                ? Colors.white
                : Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isPrimary
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.28),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13.5,
                color: isPrimary ? const Color(0xFF0F172A) : Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isPrimary ? const Color(0xFF0F172A) : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPayrollHeroKpiChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.78),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileTabNav() {
    final tabs = [
      ('Monthly Payroll Register', LucideIcons.fileText),
      ('Salary Structures (CTC)', LucideIcons.creditCard),
      ('Compliance (PF / ESI / PAN)', LucideIcons.shieldCheck),
      ('Employee Loans', LucideIcons.slidersHorizontal),
      ('Salary Advances', LucideIcons.zap),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: List.generate(tabs.length, (idx) {
          final selected = _activeTab == idx;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => setState(() => _activeTab = idx),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFF0F172A) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF0F172A)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      tabs[idx].$2,
                      size: 13.5,
                      color:
                          selected ? Colors.white : const Color(0xFF475569),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tabs[idx].$1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            selected ? Colors.white : const Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildTabBar(bool isMobile) {
    final tabs = [
      _TabConfig(
        title: 'Monthly Payroll Register',
        icon: LucideIcons.fileText,
        activeColor: const Color(0xFFE11D48),
      ),
      _TabConfig(
        title: 'Salary Structures (CTC)',
        icon: LucideIcons.creditCard,
        activeColor: const Color(0xFF2563EB),
      ),
      _TabConfig(
        title: 'Compliance (PF / ESI / PAN)',
        icon: LucideIcons.shieldCheck,
        activeColor: const Color(0xFF7C3AED),
      ),
      _TabConfig(
        title: 'Employee Loans',
        icon: LucideIcons.slidersHorizontal,
        activeColor: const Color(0xFF059669),
      ),
      _TabConfig(
        title: 'Salary Advances',
        icon: LucideIcons.zap,
        activeColor: const Color(0xFFD97706),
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
                onTap: () => setState(() => _activeTab = index),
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
                              color: tab.activeColor.withValues(alpha: 0.22),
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

  Widget _buildErrorBanner(String message, VoidCallback onRetry) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.circleAlert, size: 16, color: Color(0xFFDC2626)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 0: MONTHLY PAYROLL REGISTER
  // ═══════════════════════════════════════════════════════════════
  Future<void> _confirmAndDeletePayroll(HrPayrollRecord record) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Payroll Record'),
        content: Text('Delete ${record.payslipRef} for ${record.employeeName}?'),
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
    if (ok == true && mounted) {
      await ref.read(hrPayrollStateProvider.notifier).deletePayroll(record);
    }
  }

  Widget _buildRegisterContent(bool isMobile, HrPayrollState payrollState) {
    final filtered = _filterPayroll(payrollState.register.data);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.0),
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (payrollState.register.error != null)
            _buildErrorBanner(
              payrollState.register.error!,
              () => ref.read(hrPayrollStateProvider.notifier).loadPayroll(),
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              final searchField = Container(
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'Search salary register...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(LucideIcons.search, size: 16, color: Color(0xFF94A3B8)),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 14, color: Color(0xFF94A3B8)),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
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

              final monthDropdown = Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  const Text(
                    'Payroll Month:',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 190),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: _monthOptions.any((m) => m.apiValue == payrollState.selectedMonth)
                              ? payrollState.selectedMonth
                              : '',
                          icon: const Icon(LucideIcons.chevronDown, size: 15, color: Color(0xFF64748B)),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                          items: _monthOptions.map((m) {
                            return DropdownMenuItem(
                              value: m.apiValue,
                              child: Text(
                                m.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              ref.read(hrPayrollStateProvider.notifier).setMonth(val);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh Payroll Register',
                    onPressed: payrollState.register.isLoading
                        ? null
                        : () => ref.read(hrPayrollStateProvider.notifier).refreshAll(),
                    icon: const Icon(LucideIcons.refreshCw, size: 16, color: Color(0xFF475569)),
                  ),
                ],
              );

              if (constraints.maxWidth < 650) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    searchField,
                    const SizedBox(height: 12),
                    monthDropdown,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: 16),
                  monthDropdown,
                ],
              );
            },
          ),
          const SizedBox(height: 18),

          LayoutBuilder(
            builder: (context, constraints) {
              const minWidth = 1300.0;
              final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
                            bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(flex: 14, child: _buildSortableHeader('PAYSLIP REF')),
                            Expanded(flex: 16, child: _buildSortableHeader('EMPLOYEE')),
                            Expanded(flex: 12, child: _buildSortableHeader('BASE SALARY')),
                            Expanded(flex: 12, child: _buildSortableHeader('EARNINGS')),
                            Expanded(flex: 12, child: _buildSortableHeader('DEDUCTIONS')),
                            Expanded(flex: 12, child: _buildSortableHeader('PROF. TAX (PT)')),
                            Expanded(flex: 14, child: _buildSortableHeader('NET TAKE HOME')),
                            Expanded(flex: 14, child: _buildSortableHeader('BANK ACCOUNT')),
                            Expanded(flex: 10, child: _buildSortableHeader('STATUS')),
                            SizedBox(width: 260, child: _buildSortableHeader('ACTIONS')),
                          ],
                        ),
                      ),
                      if (payrollState.register.isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (filtered.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 50),
                          alignment: Alignment.center,
                          child: const Text(
                            'No payroll records found for this selected month.',
                            style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
                          ),
                        )
                      else
                        ...PaginationControls.paginate(filtered, _registerPage).map((record) {
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => _openPayslipDetailsDialog(record),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                decoration: const BoxDecoration(
                                  border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 14,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            record.payslipRef,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF047857),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            record.month.isNotEmpty ? 'Month: ${record.month}' : '—',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 16,
                                      child: Text(
                                        record.employeeName,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 12,
                                      child: Text(
                                        '₹${_formatInr(record.baseSalary)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF047857),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 12,
                                      child: Text(
                                        '₹${_formatInr(record.otherEarnings)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF047857),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 12,
                                      child: Text(
                                        '-₹${_formatInr(record.totalDeductions)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFDC2626),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 12,
                                      child: Text(
                                        record.professionalTax > 0
                                            ? '-₹${_formatInr(record.professionalTax)}'
                                            : '—',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFD97706),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 14,
                                      child: Text(
                                        '₹${_formatInr(record.netPay)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF15803D),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 14,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            record.bankName.isNotEmpty ? record.bankName : '—',
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF065F46)),
                                          ),
                                          if (record.maskedBankAccount.isNotEmpty)
                                            Text(
                                              record.maskedBankAccount,
                                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 10,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: record.isPaid
                                                ? const Color(0xFFDCFCE7)
                                                : const Color(0xFFFEF3C7),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            record.status.toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: record.isPaid
                                                  ? const Color(0xFF16A34A)
                                                  : const Color(0xFFD97706),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 260,
                                      child: Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          InkWell(
                                            onTap: () => _openPayslipDetailsDialog(record),
                                            borderRadius: BorderRadius.circular(7),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF0FDF4),
                                                borderRadius: BorderRadius.circular(7),
                                                border: Border.all(color: const Color(0xFFBBF7D0)),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(LucideIcons.receiptText, size: 12, color: Color(0xFF15803D)),
                                                  SizedBox(width: 4),
                                                  Text('Payslip', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D))),
                                                ],
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => _openEditPayslipDialog(record),
                                            borderRadius: BorderRadius.circular(7),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(7),
                                                border: Border.all(color: const Color(0xFFE2E8F0)),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(LucideIcons.pencil, size: 12, color: Color(0xFF334155)),
                                                  SizedBox(width: 4),
                                                  Text('Edit', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                                                ],
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => _confirmAndDeletePayroll(record),
                                            borderRadius: BorderRadius.circular(7),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFEF2F2),
                                                borderRadius: BorderRadius.circular(7),
                                                border: Border.all(color: const Color(0xFFFECACA)),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(LucideIcons.trash2, size: 12, color: Color(0xFFDC2626)),
                                                  SizedBox(width: 4),
                                                  Text('Delete', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFDC2626))),
                                                ],
                                              ),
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
                        }),
                      if (filtered.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: PaginationControls(
                            totalItems: filtered.length,
                            currentPage: _registerPage,
                            itemLabel: 'payroll records',
                            onPageChanged: (p) => setState(() => _registerPage = p),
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
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: SALARY STRUCTURES (CTC)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildStructuresContent(bool isMobile) {
    final staffState = ref.watch(hrStaffStateProvider);
    final employees = staffState.employees.data;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Compensation Breakdown Structure (Annual CTC)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              const minWidth = 850.0;
              final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0)),
                            bottom: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Row(
                          children: const [
                            Expanded(flex: 22, child: _TableHeaderText('Employee Name')),
                            Expanded(flex: 19, child: _TableHeaderText('Basic Base Salary')),
                            Expanded(flex: 21, child: _TableHeaderText('House Rent Allowance (HRA)')),
                            Expanded(flex: 18, child: _TableHeaderText('Special Allowances')),
                            Expanded(flex: 20, child: _TableHeaderText('Approx Annual Cost (CTC)')),
                          ],
                        ),
                      ),
                      if (staffState.employees.isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (employees.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          alignment: Alignment.center,
                          child: const Text(
                            'No salary structures have been configured.',
                            style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ...PaginationControls.paginate(employees, _structuresPage).map((e) {
                          final monthlyGross = e.baseSalary + e.hra + e.bonus;
                          final annualCtc = monthlyGross * 12;
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                            ),
                            child: Row(
                              children: [
                                Expanded(flex: 22, child: Text(e.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                Expanded(flex: 19, child: Text('₹${_formatInr(e.baseSalary)} / Month', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155)))),
                                Expanded(flex: 21, child: Text('₹${_formatInr(e.hra)} / Month', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                Expanded(flex: 18, child: Text('₹${_formatInr(e.bonus)} / Month', style: const TextStyle(fontSize: 13, color: Color(0xFF475569)))),
                                Expanded(flex: 20, child: Text('₹${_formatInr(annualCtc)}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF047857)))),
                              ],
                            ),
                          );
                        }),
                      if (employees.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: PaginationControls(
                            totalItems: employees.length,
                            currentPage: _structuresPage,
                            itemLabel: 'employees',
                            onPageChanged: (p) => setState(() => _structuresPage = p),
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
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 2: COMPLIANCE (PF / ESI / PAN)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildComplianceContent(bool isMobile, HrPayrollState payrollState) {
    final staffState = ref.watch(hrStaffStateProvider);
    final employees = staffState.employees.data;
    final payrollByEmpId = <String, HrPayrollRecord>{};
    final payrollByName = <String, HrPayrollRecord>{};
    for (final r in payrollState.register.data) {
      if (r.employeeId.isNotEmpty) {
        payrollByEmpId.putIfAbsent(r.employeeId, () => r);
      }
      final nameKey = r.employeeName.trim().toLowerCase();
      if (nameKey.isNotEmpty) {
        payrollByName.putIfAbsent(nameKey, () => r);
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Statutory EPF, ESI, PAN Compliance Identifiers',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              const minWidth = 960.0;
              final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0)),
                            bottom: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Row(
                          children: const [
                            Expanded(flex: 18, child: _TableHeaderText('Employee Name')),
                            Expanded(flex: 18, child: _TableHeaderText('PAN Number')),
                            Expanded(flex: 20, child: _TableHeaderText('Universal Account Number (UAN)')),
                            Expanded(flex: 18, child: _TableHeaderText('ESI Identification No')),
                            Expanded(flex: 20, child: _TableHeaderText('Monthly EPF Contribution')),
                            Expanded(flex: 14, child: _TableHeaderText('Professional Tax (PT)')),
                          ],
                        ),
                      ),
                      if (staffState.employees.isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (employees.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          alignment: Alignment.center,
                          child: const Text(
                            'No compliance records available for this period.',
                            style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ...PaginationControls.paginate(employees, _structuresPage).map((e) {
                          final rec = payrollByEmpId[e.id] ??
                              payrollByName[e.name.trim().toLowerCase()];
                          final effectiveBase =
                              (rec != null && rec.baseSalary > 0)
                                  ? rec.baseSalary
                                  : e.baseSalary;
                          final autoEpf =
                              (effectiveBase * 0.12).roundToDouble();
                          final epfStr = rec != null && rec.epf > 0
                              ? '₹${_formatInr(rec.epf)}'
                              : (autoEpf > 0
                                  ? '₹${_formatInr(autoEpf)} (Auto EPF 12%)'
                                  : 'Not filed');
                          final ptStr = rec != null && rec.professionalTax > 0
                              ? '₹${_formatInr(rec.professionalTax)}'
                              : (effectiveBase > 0 ? '₹200' : '—');

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                            ),
                            child: Row(
                              children: [
                                Expanded(flex: 18, child: Text(e.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                Expanded(flex: 18, child: Text(e.maskedPan, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                Expanded(flex: 20, child: Text(e.pfNumber.isNotEmpty ? e.pfNumber : 'Not provided', style: const TextStyle(fontSize: 12, color: Color(0xFF475569)))),
                                Expanded(flex: 18, child: Text(e.esiNumber.isNotEmpty ? e.esiNumber : 'Not provided', style: const TextStyle(fontSize: 12, color: Color(0xFF475569)))),
                                Expanded(flex: 20, child: Text(epfStr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                Expanded(flex: 14, child: Text(ptStr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFD97706)))),
                              ],
                            ),
                          );
                        }),
                      if (employees.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: PaginationControls(
                            totalItems: employees.length,
                            currentPage: _compliancePage,
                            itemLabel: 'employees',
                            onPageChanged: (p) => setState(() => _compliancePage = p),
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
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 3: EMPLOYEE LOANS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildLoansContent(bool isMobile, HrPayrollState payrollState) {
    final loans = payrollState.loans.data;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (payrollState.loans.error != null)
            _buildErrorBanner(
              payrollState.loans.error!,
              () => ref.read(hrPayrollStateProvider.notifier).loadLoans(),
            ),
          const Text(
            'Active Employee Loans',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 3),
          const Text(
            'Track long-term employee loans, tenure duration, and monthly recurring EMI deductions.',
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              const minWidth = 980.0;
              final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0)),
                            bottom: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Row(
                          children: const [
                            Expanded(flex: 18, child: _TableHeaderText('Employee Name')),
                            Expanded(flex: 16, child: _TableHeaderText('Granted Loan Amount')),
                            Expanded(flex: 18, child: _TableHeaderText('Monthly EMI deduction')),
                            Expanded(flex: 18, child: _TableHeaderText('Remaining Loan Balance')),
                            Expanded(flex: 15, child: _TableHeaderText('Deduction Duration')),
                            Expanded(flex: 11, child: _TableHeaderText('Status')),
                            Expanded(flex: 12, child: Align(alignment: Alignment.centerRight, child: _TableHeaderText('Actions'))),
                          ],
                        ),
                      ),
                      if (payrollState.loans.isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (loans.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          alignment: Alignment.center,
                          child: const Text(
                            'No active employee loans found.',
                            style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ...PaginationControls.paginate(loans, _loansPage).map((l) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                            ),
                            child: Row(
                              children: [
                                Expanded(flex: 18, child: Text(l.employeeName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                Expanded(flex: 16, child: Text('₹${_formatInr(l.amount)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155)))),
                                Expanded(flex: 18, child: Text('-₹${_formatInr(l.emiAmount)} / Month', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFDC2626)))),
                                Expanded(flex: 18, child: Text('₹${_formatInr(l.remainingBalance)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                Expanded(flex: 15, child: Text('${l.emiMonths} Months', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                Expanded(
                                  flex: 11,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        l.status,
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 12,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: InkWell(
                                      onTap: () async {
                                        try {
                                          final ok = await ref.read(hrPayrollStateProvider.notifier).deleteLoan(l);
                                          _showSnack(
                                            ok
                                                ? 'Loan #${l.id} deleted.'
                                                : 'Loan deletion endpoint is not available on the backend.',
                                            ok ? const Color(0xFFDC2626) : const Color(0xFFD97706),
                                          );
                                        } catch (e) {
                                          _showSnack('Failed to delete loan: $e', const Color(0xFFDC2626));
                                        }
                                      },
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEE2E2),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: const Color(0xFFFECACA)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: const [
                                            Icon(LucideIcons.trash2, size: 12, color: Color(0xFFDC2626)),
                                            SizedBox(width: 4),
                                            Text('Delete', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      if (loans.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: PaginationControls(
                            totalItems: loans.length,
                            currentPage: _loansPage,
                            itemLabel: 'loans',
                            onPageChanged: (p) => setState(() => _loansPage = p),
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
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 4: SALARY ADVANCES
  // ═══════════════════════════════════════════════════════════════
  Widget _buildSalaryAdvancesContent(bool isMobile, HrPayrollState payrollState) {
    final advances = payrollState.advances.data;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (payrollState.advances.error != null)
            _buildErrorBanner(
              payrollState.advances.error!,
              () => ref.read(hrPayrollStateProvider.notifier).loadAdvances(),
            ),
          const Text(
            'Disbursed Salary Advances',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 3),
          const Text(
            'Manage immediate emergency payouts and advances slated for recovery in upcoming payroll cycles.',
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              const minWidth = 980.0;
              final width = math.max(constraints.maxWidth, minWidth);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0)),
                            bottom: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Row(
                          children: const [
                            Expanded(flex: 16, child: _TableHeaderText('Employee Name')),
                            Expanded(flex: 15, child: _TableHeaderText('Advance Amount')),
                            Expanded(flex: 14, child: _TableHeaderText('Disbursal Date')),
                            Expanded(flex: 19, child: _TableHeaderText('Recovery Payroll Month')),
                            Expanded(flex: 18, child: _TableHeaderText('Reason / Purpose')),
                            Expanded(flex: 11, child: _TableHeaderText('Status')),
                            Expanded(flex: 12, child: Align(alignment: Alignment.centerRight, child: _TableHeaderText('Actions'))),
                          ],
                        ),
                      ),
                      if (payrollState.advances.isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (advances.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          alignment: Alignment.center,
                          child: const Text(
                            'No salary advances found.',
                            style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ...PaginationControls.paginate(advances, _advancesPage).map((adv) {
                          final dateStr = formatLocalYyyyMmDd(adv.disbursalDate);
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                            ),
                            child: Row(
                              children: [
                                Expanded(flex: 16, child: Text(adv.employeeName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                Expanded(flex: 15, child: Text('₹${_formatInr(adv.amount)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFD97706)))),
                                Expanded(flex: 14, child: Text(dateStr, style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)))),
                                Expanded(flex: 19, child: Text(adv.recoveryMonth.isNotEmpty ? adv.recoveryMonth : 'Next Payroll', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)))),
                                Expanded(flex: 18, child: Text(adv.reason.isEmpty ? '-' : adv.reason, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                                Expanded(
                                  flex: 11,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        adv.status,
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFD97706)),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 12,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: InkWell(
                                      onTap: () async {
                                        try {
                                          final ok = await ref.read(hrPayrollStateProvider.notifier).deleteAdvance(adv);
                                          _showSnack(
                                            ok
                                                ? 'Advance #${adv.id} deleted.'
                                                : 'Advance deletion endpoint is not available on the backend.',
                                            ok ? const Color(0xFFDC2626) : const Color(0xFFD97706),
                                          );
                                        } catch (e) {
                                          _showSnack('Failed to delete advance: $e', const Color(0xFFDC2626));
                                        }
                                      },
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEE2E2),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: const Color(0xFFFECACA)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: const [
                                            Icon(LucideIcons.trash2, size: 12, color: Color(0xFFDC2626)),
                                            SizedBox(width: 4),
                                            Text('Delete', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      if (advances.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: PaginationControls(
                            totalItems: advances.length,
                            currentPage: _advancesPage,
                            itemLabel: 'advances',
                            onPageChanged: (p) => setState(() => _advancesPage = p),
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
    );
  }

  Widget _buildSortableHeader(String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF64748B),
              letterSpacing: 0.4,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: const Icon(LucideIcons.listFilter, size: 10, color: Color(0xFF94A3B8)),
        ),
      ],
    );
  }
}

class _TableHeaderText extends StatelessWidget {
  final String text;
  const _TableHeaderText(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: Color(0xFF64748B),
        letterSpacing: 0.3,
      ),
    );
  }
}

Widget _dialogFieldBox(
  TextEditingController ctrl,
  String hint, {
  bool isNumeric = false,
  ValueChanged<String>? onChanged,
  bool readOnly = false,
}) {
  return Container(
    height: 44,
    decoration: BoxDecoration(
      color: readOnly ? const Color(0xFFF8FAFC) : Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFE2E8F0)),
    ),
    child: TextField(
      controller: ctrl,
      readOnly: readOnly,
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

// ═══════════════════════════════════════════════════════════════
// DIALOG: DISBURSE SALARY ADVANCE (POST /payroll/advances)
// ═══════════════════════════════════════════════════════════════

class _DisburseSalaryAdvanceDialog extends StatefulWidget {
  final List<HrStaffEmployeeModel> employees;
  final Future<void> Function(
    HrStaffEmployeeModel emp,
    double amount,
    String reason,
    String recoveryMonth,
  ) onDisburse;

  const _DisburseSalaryAdvanceDialog({
    required this.employees,
    required this.onDisburse,
  });

  @override
  State<_DisburseSalaryAdvanceDialog> createState() =>
      _DisburseSalaryAdvanceDialogState();
}

class _DisburseSalaryAdvanceDialogState
    extends State<_DisburseSalaryAdvanceDialog> {
  HrStaffEmployeeModel? _selectedEmployee;
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _reasonCtrl = TextEditingController();
  String _recoveryMonth = 'Immediate (Next Payroll)';
  bool _submitting = false;
  String? _error;

  final List<String> _monthOptions = const [
    'Immediate (Next Payroll)',
    'November 2026',
    'December 2026',
    'January 2027',
    'February 2027',
    'March 2027',
  ];

  @override
  void dispose() {
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final emp = _selectedEmployee;
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final reason = _reasonCtrl.text.trim();
    if (emp == null) {
      setState(() => _error = 'Please select an employee.');
      return;
    }
    if (amount <= 0) {
      setState(() => _error = 'Please enter a valid positive advance amount.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onDisburse(
        emp,
        amount,
        reason.isEmpty ? 'Salary advance' : reason,
        _recoveryMonth,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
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
          width: 440,
          constraints: BoxConstraints(maxWidth: 460, maxHeight: maxHeight),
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Center(
                              child: Icon(LucideIcons.zap, size: 18, color: Color(0xFFD97706)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Flexible(
                            child: Text(
                              'Disburse Salary Advance',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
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
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(LucideIcons.x, size: 15, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                ],
                const Text('Select Employee', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                const SizedBox(height: 6),
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<HrStaffEmployeeModel>(
                      value: _selectedEmployee,
                      hint: const Text('-- Select Employee --', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                      isExpanded: true,
                      icon: const Icon(LucideIcons.chevronDown, size: 16, color: Color(0xFF64748B)),
                      items: widget.employees.map((emp) {
                        return DropdownMenuItem(
                          value: emp,
                          child: Text(emp.name, style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A))),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedEmployee = val),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Advance Amount (₹)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                const SizedBox(height: 6),
                _dialogFieldBox(_amountCtrl, 'e.g. 5000', isNumeric: true),
                const SizedBox(height: 14),
                const Text('Recovery Payroll Month', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                const SizedBox(height: 6),
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _recoveryMonth,
                      isExpanded: true,
                      icon: const Icon(LucideIcons.chevronDown, size: 16, color: Color(0xFF64748B)),
                      items: _monthOptions.map((m) {
                        return DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 13)));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _recoveryMonth = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Reason / Purpose', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                const SizedBox(height: 6),
                _dialogFieldBox(_reasonCtrl, 'e.g. Medical emergency'),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _submitting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Disburse Salary Advance', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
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

// ═══════════════════════════════════════════════════════════════
// DIALOG: ALLOCATE EMPLOYEE LOAN (POST /payroll/loans)
// ═══════════════════════════════════════════════════════════════

class _GrantEmployeeLoanDialog extends StatefulWidget {
  final List<HrStaffEmployeeModel> employees;
  final Future<void> Function(
    HrStaffEmployeeModel emp,
    double amount,
    int emiMonths,
    double interestRate,
  ) onGrantLoan;

  const _GrantEmployeeLoanDialog({
    required this.employees,
    required this.onGrantLoan,
  });

  @override
  State<_GrantEmployeeLoanDialog> createState() =>
      _GrantEmployeeLoanDialogState();
}

class _GrantEmployeeLoanDialogState extends State<_GrantEmployeeLoanDialog> {
  HrStaffEmployeeModel? _selectedEmployee;
  final _amountCtrl = TextEditingController();
  final _monthsCtrl = TextEditingController();
  final _interestCtrl = TextEditingController(text: '0');
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _monthsCtrl.dispose();
    _interestCtrl.dispose();
    super.dispose();
  }

  double get _previewEmi {
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final months = int.tryParse(_monthsCtrl.text.trim()) ?? 0;
    if (amt <= 0 || months <= 0) return 0;
    return amt / months;
  }

  Future<void> _submit() async {
    final emp = _selectedEmployee;
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final months = int.tryParse(_monthsCtrl.text.trim()) ?? 0;
    final rate = double.tryParse(_interestCtrl.text.trim()) ?? 0;

    if (emp == null) {
      setState(() => _error = 'Please select an employee.');
      return;
    }
    if (amount <= 0) {
      setState(() => _error = 'Please enter a valid loan amount.');
      return;
    }
    if (months <= 0) {
      setState(() => _error = 'Please enter EMI duration in months.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onGrantLoan(emp, amount, months, rate);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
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
          width: 440,
          constraints: BoxConstraints(maxWidth: 460, maxHeight: maxHeight),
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Center(
                            child: Icon(LucideIcons.slidersHorizontal, size: 18, color: Color(0xFF059669)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'Allocate Employee Loan',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                      ],
                    ),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(15)),
                        child: const Icon(LucideIcons.x, size: 15, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                ],
                const Text('Select Employee', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                const SizedBox(height: 6),
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<HrStaffEmployeeModel>(
                      value: _selectedEmployee,
                      hint: const Text('-- Select Employee --', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                      isExpanded: true,
                      icon: const Icon(LucideIcons.chevronDown, size: 16, color: Color(0xFF64748B)),
                      items: widget.employees.map((emp) {
                        return DropdownMenuItem(value: emp, child: Text(emp.name, style: const TextStyle(fontSize: 13)));
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedEmployee = val),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Loan Amount (₹)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                const SizedBox(height: 6),
                _dialogFieldBox(_amountCtrl, 'e.g. 20000', isNumeric: true, onChanged: (_) => setState(() {})),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('EMI Months', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                          const SizedBox(height: 6),
                          _dialogFieldBox(_monthsCtrl, 'e.g. 4', isNumeric: true, onChanged: (_) => setState(() {})),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Interest Rate (%)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                          const SizedBox(height: 6),
                          _dialogFieldBox(_interestCtrl, '0', isNumeric: true),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_previewEmi > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Estimated Monthly EMI:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF065F46))),
                        Text('₹${_previewEmi.toStringAsFixed(0)} / mo', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF047857))),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _submitting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Allocate Loan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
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

// ═══════════════════════════════════════════════════════════════
// DIALOG: PROCESS MONTHLY PAYROLL (POST /payroll/process)
// ═══════════════════════════════════════════════════════════════

class _ProcessMonthlyPayrollDialog extends StatefulWidget {
  final List<HrStaffEmployeeModel> employees;
  final String initialMonth;
  final Future<void> Function(
    String monthApi,
    List<HrStaffEmployeeModel> selectedEmployees,
    bool includeAttendance,
  ) onProcess;

  const _ProcessMonthlyPayrollDialog({
    required this.employees,
    required this.initialMonth,
    required this.onProcess,
  });

  @override
  State<_ProcessMonthlyPayrollDialog> createState() =>
      _ProcessMonthlyPayrollDialogState();
}

class _ProcessMonthlyPayrollDialogState
    extends State<_ProcessMonthlyPayrollDialog> {
  static const List<_MonthOption> _months = [
    _MonthOption('January 2026', '2026-01'),
    _MonthOption('February 2026', '2026-02'),
    _MonthOption('March 2026', '2026-03'),
    _MonthOption('April 2026', '2026-04'),
    _MonthOption('May 2026', '2026-05'),
    _MonthOption('June 2026', '2026-06'),
    _MonthOption('July 2026', '2026-07'),
    _MonthOption('August 2026', '2026-08'),
    _MonthOption('September 2026', '2026-09'),
    _MonthOption('October 2026', '2026-10'),
    _MonthOption('November 2026', '2026-11'),
    _MonthOption('December 2026', '2026-12'),
    _MonthOption('January 2027', '2027-01'),
    _MonthOption('February 2027', '2027-02'),
    _MonthOption('March 2027', '2027-03'),
  ];

  late String _selectedMonthApi;
  HrStaffEmployeeModel? _selectedEmployee;
  final _basicCtrl = TextEditingController();
  final _hraCtrl = TextEditingController();
  final _specialCtrl = TextEditingController();
  final _bonusCtrl = TextEditingController();
  final _overtimeCtrl = TextEditingController();
  final _esiCtrl = TextEditingController();
  final _ptCtrl = TextEditingController();
  final _tdsCtrl = TextEditingController();
  bool _includeAttendance = true;
  bool _deductPf = false;
  bool _deductTds = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedMonthApi = _months.any((m) => m.apiValue == widget.initialMonth)
        ? widget.initialMonth
        : '2026-12';
  }

  @override
  void dispose() {
    _basicCtrl.dispose();
    _hraCtrl.dispose();
    _specialCtrl.dispose();
    _bonusCtrl.dispose();
    _overtimeCtrl.dispose();
    _esiCtrl.dispose();
    _ptCtrl.dispose();
    _tdsCtrl.dispose();
    super.dispose();
  }

  void _onEmployeeSelected(HrStaffEmployeeModel? emp) {
    setState(() {
      _selectedEmployee = emp;
      _error = null;
      if (emp != null) {
        _basicCtrl.text = emp.baseSalary > 0 ? emp.baseSalary.toStringAsFixed(0) : '';
        _hraCtrl.text = emp.hra > 0 ? emp.hra.toStringAsFixed(0) : '';
        _bonusCtrl.text = emp.bonus > 0 ? emp.bonus.toStringAsFixed(0) : '';
      } else {
        _basicCtrl.clear();
        _hraCtrl.clear();
        _bonusCtrl.clear();
      }
    });
  }

  double _val(TextEditingController ctrl) => double.tryParse(ctrl.text.trim()) ?? 0.0;
  double get _computedPf => _deductPf ? (_val(_basicCtrl) * 0.12) : 0.0;
  double get _computedTds => _deductTds ? _val(_tdsCtrl) : 0.0;
  double get _grossEarnings =>
      _val(_basicCtrl) + _val(_hraCtrl) + _val(_specialCtrl) + _val(_bonusCtrl) + _val(_overtimeCtrl);
  double get _totalDeductions => _computedPf + _val(_esiCtrl) + _val(_ptCtrl) + _computedTds;
  double get _netTakeHome => math.max(0.0, _grossEarnings - _totalDeductions);

  Future<void> _submit() async {
    final emp = _selectedEmployee;
    if (emp == null) {
      setState(() => _error = 'Please select a staff member.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onProcess(_selectedMonthApi, [emp], _includeAttendance);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.92;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Center(
        child: Container(
          width: 520,
          constraints: BoxConstraints(maxWidth: 540, maxHeight: maxHeight),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Process Monthly Payroll',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(16)),
                        child: const Icon(LucideIcons.x, size: 15, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Payroll Month', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          Container(
                            height: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedMonthApi,
                                isExpanded: true,
                                icon: const Icon(LucideIcons.chevronDown, size: 15, color: Color(0xFF64748B)),
                                items: _months.map((m) {
                                  return DropdownMenuItem(
                                    value: m.apiValue,
                                    child: Text(m.label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF065F46))),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => _selectedMonthApi = val);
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
                          const Text('Select Employee', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          Container(
                            height: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<HrStaffEmployeeModel>(
                                value: _selectedEmployee,
                                hint: const Text('-- Staff Member --', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                                isExpanded: true,
                                icon: const Icon(LucideIcons.chevronDown, size: 15, color: Color(0xFF64748B)),
                                items: widget.employees.map((emp) {
                                  return DropdownMenuItem(
                                    value: emp,
                                    child: Text(emp.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF065F46))),
                                  );
                                }).toList(),
                                onChanged: _onEmployeeSelected,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Include Attendance Logs in Backend Calculation', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                  value: _includeAttendance,
                  activeColor: const Color(0xFF7C3AED),
                  onChanged: (v) => setState(() => _includeAttendance = v ?? true),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Basic Base Salary (₹)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _dialogFieldBox(_basicCtrl, 'From employee profile', isNumeric: true, onChanged: (_) => setState(() {})),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('HRA Allowance (₹)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _dialogFieldBox(_hraCtrl, 'From employee profile', isNumeric: true, onChanged: (_) => setState(() {})),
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
                          const Text('Special Allowance', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _dialogFieldBox(_specialCtrl, '0', isNumeric: true, onChanged: (_) => setState(() {})),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Bonus / Incentives', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _dialogFieldBox(_bonusCtrl, '0', isNumeric: true, onChanged: (_) => setState(() {})),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Overtime Pay', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          _dialogFieldBox(_overtimeCtrl, '0', isNumeric: true, onChanged: (_) => setState(() {})),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _deductPf = !_deductPf),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 22,
                                height: 22,
                                child: Checkbox(
                                  value: _deductPf,
                                  onChanged: (v) => setState(() => _deductPf = v ?? false),
                                  activeColor: const Color(0xFF7C3AED),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Deduct 12% PF', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                                    Text('Est: ₹${_computedPf.toStringAsFixed(0)}', style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _deductTds = !_deductTds),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 22,
                                height: 22,
                                child: Checkbox(
                                  value: _deductTds,
                                  onChanged: (v) => setState(() => _deductTds = v ?? false),
                                  activeColor: const Color(0xFF7C3AED),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Deduct TDS', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                                    Text(_deductTds ? 'Est: ₹${_computedTds.toStringAsFixed(0)}' : 'No TDS Deduction', style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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
                      const Text(
                        'SALARY PROCESSING PREVIEW',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF334155), letterSpacing: 0.4),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFD1FAE5)),
                              ),
                              child: Column(
                                children: [
                                  const Text('Gross Earnings', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF047857))),
                                  const SizedBox(height: 3),
                                  Text('₹${_grossEarnings.toStringAsFixed(0)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF047857))),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFFEE2E2)),
                              ),
                              child: Column(
                                children: [
                                  const Text('Total Deductions', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFDC2626))),
                                  const SizedBox(height: 3),
                                  Text('-₹${_totalDeductions.toStringAsFixed(0)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFFDC2626))),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFDBEAFE)),
                              ),
                              child: Column(
                                children: [
                                  const Text('Net Take-Home', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF1D4ED8))),
                                  const SizedBox(height: 3),
                                  Text('₹${_netTakeHome.toStringAsFixed(0)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _submitting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Settle Monthly Take-Home Salary', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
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

// ═══════════════════════════════════════════════════════════════
// DIALOG: PAYSLIP DETAILS (WITH RELEASE, EDIT, DELETE)
// ═══════════════════════════════════════════════════════════════

class _PayslipDetailsDialog extends StatelessWidget {
  final HrPayrollRecord record;
  final String pan;
  final String uan;
  final VoidCallback onRelease;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _PayslipDetailsDialog({
    required this.record,
    required this.pan,
    required this.uan,
    required this.onRelease,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.9;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 560,
          constraints: BoxConstraints(maxWidth: 580, maxHeight: maxHeight),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 28,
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
                      decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(10)),
                      child: const Center(child: Icon(LucideIcons.fileText, size: 18, color: Color(0xFF166534))),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Payslip: ${record.payslipRef}',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${record.employeeName} · ${record.month}',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    if (!record.isPaid) ...[
                      ElevatedButton.icon(
                        onPressed: onRelease,
                        icon: const Icon(LucideIcons.send, size: 12),
                        label: const Text('Release', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(LucideIcons.pencil, size: 12),
                        label: const Text('Edit', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF334155),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      TextButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(LucideIcons.trash2, size: 12, color: Color(0xFFDC2626)),
                        label: const Text('Delete', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xFFFEE2E2),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(16)),
                        child: const Icon(LucideIcons.x, size: 16, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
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
                                const Text('BANK DISBURSEMENT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF166534))),
                                const SizedBox(height: 3),
                                Text(record.bankName.isNotEmpty ? record.bankName : '—', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                                Text('A/C: ${record.maskedBankAccount.isNotEmpty ? record.maskedBankAccount : '—'}', style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('COMPLIANCE PORTAL IDS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF166534))),
                                const SizedBox(height: 3),
                                Text('PAN: $pan', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                                Text('UAN: $uan', style: const TextStyle(fontSize: 10.5, color: Color(0xFF475569))),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(10)),
                              child: Column(
                                children: [
                                  const Text('GROSS EARNINGS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF166534))),
                                  const SizedBox(height: 4),
                                  Text('₹${record.grossEarnings.toStringAsFixed(0)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF16A34A))),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(10)),
                              child: Column(
                                children: [
                                  const Text('TOTAL DEDUCTIONS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF991B1B))),
                                  const SizedBox(height: 4),
                                  Text('-₹${record.totalDeductions.toStringAsFixed(0)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFFDC2626))),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(10)),
                              child: Column(
                                children: [
                                  const Text('NET TAKE HOME', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF94A3B8))),
                                  const SizedBox(height: 4),
                                  Text('₹${record.netPay.toStringAsFixed(0)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
                                ],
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('EARNINGS BREAKDOWN', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                          const SizedBox(height: 8),
                          _buildDetailRow('Basic Salary', '₹${record.baseSalary.toStringAsFixed(0)}'),
                          _buildDetailRow('HRA Allowance', '₹${record.hra.toStringAsFixed(0)}'),
                          _buildDetailRow('Special Allowance', '₹${record.specialAllowance.toStringAsFixed(0)}'),
                          _buildDetailRow('Bonus / Incentive', '₹${record.bonus.toStringAsFixed(0)}'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('STATUTORY DEDUCTIONS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                          const SizedBox(height: 8),
                          _buildDetailRow('EPF', '-₹${record.epf.toStringAsFixed(0)}', isRed: true),
                          _buildDetailRow('ESI', '-₹${record.esi.toStringAsFixed(0)}', isRed: true),
                          _buildDetailRow('TDS', '-₹${record.tds.toStringAsFixed(0)}', isRed: true),
                          _buildDetailRow('Professional Tax', '-₹${record.professionalTax.toStringAsFixed(0)}', isRed: true),
                        ],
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

  Widget _buildDetailRow(String label, String value, {bool isRed = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isRed ? const Color(0xFFDC2626) : const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// DIALOG: RELEASE SALARY (POST /payroll/:id/release)
// ═══════════════════════════════════════════════════════════════

class _ReleaseSalaryDialog extends StatefulWidget {
  final HrPayrollRecord record;
  final Future<void> Function(String mode, String date, String refNo) onRelease;

  const _ReleaseSalaryDialog({
    required this.record,
    required this.onRelease,
  });

  @override
  State<_ReleaseSalaryDialog> createState() => _ReleaseSalaryDialogState();
}

class _ReleaseSalaryDialogState extends State<_ReleaseSalaryDialog> {
  String _paymentMode = 'Bank Transfer';
  late final TextEditingController _dateCtrl;
  final _refCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _dateCtrl = TextEditingController(text: formatLocalYyyyMmDd(DateTime.now()));
  }

  @override
  void dispose() {
    _dateCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final date = _dateCtrl.text.trim();
    final refNo = _refCtrl.text.trim();
    if (date.isEmpty || refNo.isEmpty) {
      setState(() => _error = 'Please enter payment date and reference number.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onRelease(_paymentMode, date, refNo);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Release Salary — ${widget.record.employeeName}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 6),
              Text(
                'Net Take-Home: ₹${widget.record.netPay.toStringAsFixed(0)} (${widget.record.month})',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF047857)),
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                Text(_error!, style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626))),
                const SizedBox(height: 10),
              ],
              const Text('Payment Mode', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
              const SizedBox(height: 6),
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _paymentMode,
                    isExpanded: true,
                    items: const ['Bank Transfer', 'UPI', 'Cash', 'Cheque']
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _paymentMode = v);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text('Payment Date (YYYY-MM-DD)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
              const SizedBox(height: 6),
              _dialogFieldBox(_dateCtrl, '2026-12-14'),
              const SizedBox(height: 12),
              const Text('Transaction Reference No', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
              const SizedBox(height: 6),
              _dialogFieldBox(_refCtrl, 'e.g. NEFT998877'),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                    ),
                    child: _submitting
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Confirm & Release'),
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

// ═══════════════════════════════════════════════════════════════
// DIALOG: EDIT PAYSLIP (PUT /payroll/:id)
// ═══════════════════════════════════════════════════════════════

class _EditPayslipDialog extends StatefulWidget {
  final HrPayrollRecord record;
  final Future<void> Function(double bonus, double deductions) onSave;

  const _EditPayslipDialog({
    required this.record,
    required this.onSave,
  });

  @override
  State<_EditPayslipDialog> createState() => _EditPayslipDialogState();
}

class _EditPayslipDialogState extends State<_EditPayslipDialog> {
  late final TextEditingController _bonusCtrl;
  late final TextEditingController _deductionsCtrl;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bonusCtrl = TextEditingController(text: widget.record.bonus.toStringAsFixed(0));
    _deductionsCtrl = TextEditingController(text: widget.record.totalDeductions.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _bonusCtrl.dispose();
    _deductionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final bonus = double.tryParse(_bonusCtrl.text.trim());
    final deductions = double.tryParse(_deductionsCtrl.text.trim());
    if (bonus == null || bonus < 0 || deductions == null || deductions < 0) {
      setState(() => _error = 'Please enter valid non-negative numbers.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onSave(bonus, deductions);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Edit Payroll (${widget.record.payslipRef})',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(LucideIcons.x, size: 18, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[
                Text(_error!, style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626))),
                const SizedBox(height: 10),
              ],
              const Text('Bonus (₹)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
              const SizedBox(height: 6),
              _dialogFieldBox(_bonusCtrl, '0', isNumeric: true),
              const SizedBox(height: 12),
              const Text('Deductions (₹)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
              const SizedBox(height: 6),
              _dialogFieldBox(_deductionsCtrl, '0', isNumeric: true),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _submitting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

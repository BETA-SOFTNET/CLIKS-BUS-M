import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/safe_currency_text.dart';
import '../../../widgets/app_ui_kit.dart';
import '../hr_staff/models/hr_staff_models.dart';
import '../hr_staff/providers/hr_staff_state_provider.dart';
import '../hr_staff/widgets/staff_modals.dart';

class StaffPage extends ConsumerStatefulWidget {
  const StaffPage({super.key});

  @override
  ConsumerState<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends ConsumerState<StaffPage> {
  int _activeTab = 0; // 0: Profiles, 1: Leaves & Shifts, 2: Appraisals, 3: Reimbursements
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _claimSearchController = TextEditingController();
  String _searchQuery = '';
  String _claimSearchQuery = '';
  String _selectedDepartment = 'All Departments';
  String _selectedShiftFilter = 'All Shifts';
  String _selectedBloodGroup = 'All Groups';
  String _quickFilter = 'All Staff';
  String _selectedClaimStatus = 'All Claims';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(hrStaffStateProvider.notifier)
          .initializeIfNeeded(activeTabIndex: _activeTab);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _claimSearchController.dispose();
    super.dispose();
  }

  void _setActiveTab(int index) {
    if (_activeTab == index) return;
    setState(() => _activeTab = index);
    ref.read(hrStaffStateProvider.notifier).loadTabIfNeeded(index);
  }

  List<HrStaffEmployeeModel> _filterEmployees(HrStaffState hrState) {
    final all = hrState.employees.data;
    final query = _searchQuery.trim().toLowerCase();
    final currentYear = DateTime.now().year;

    return all.where((e) {
      if (query.isNotEmpty) {
        final match = e.name.toLowerCase().contains(query) ||
            e.empId.toLowerCase().contains(query) ||
            e.email.toLowerCase().contains(query) ||
            e.phone.toLowerCase().contains(query) ||
            e.designation.toLowerCase().contains(query);
        if (!match) return false;
      }

      if (_selectedDepartment != 'All Departments' &&
          e.displayDepartment != _selectedDepartment) {
        return false;
      }
      if (_selectedShiftFilter != 'All Shifts' &&
          e.displayShift != _selectedShiftFilter) {
        return false;
      }
      if (_selectedBloodGroup != 'All Groups' &&
          e.bloodGroup != _selectedBloodGroup) {
        return false;
      }

      if (_quickFilter == 'Rating >= 4.0') {
        if ((e.performanceRating ?? 0.0) < 4.0) return false;
      } else if (_quickFilter == 'Night Shift') {
        if (!e.shift.toLowerCase().contains('night')) return false;
      } else if (_quickFilter == 'Joined in $currentYear') {
        if (e.joiningYear != currentYear) return false;
      }

      return true;
    }).toList();
  }

  List<HrStaffClaimModel> _filterClaims(HrStaffState hrState) {
    final query = _claimSearchQuery.trim().toLowerCase();
    return hrState.claims.data.where((c) {
      if (_selectedClaimStatus != 'All Claims') {
        if (_selectedClaimStatus == 'UNDER REVIEW') {
          if (!c.isPending) return false;
        } else if (c.status.toUpperCase() != _selectedClaimStatus) {
          return false;
        }
      }
      if (query.isNotEmpty) {
        return c.claimId.toLowerCase().contains(query) ||
            c.employeeName.toLowerCase().contains(query) ||
            c.description.toLowerCase().contains(query) ||
            c.receipt.toLowerCase().contains(query);
      }
      return true;
    }).toList();
  }

  List<String> _distinctDepartments(List<HrStaffEmployeeModel> list) {
    final set = <String>{'All Departments'};
    for (final e in list) {
      if (e.department.trim().isNotEmpty) set.add(e.department.trim());
    }
    return set.toList();
  }

  List<String> _distinctShifts(HrStaffState hrState) {
    final set = <String>{'All Shifts'};
    for (final e in hrState.employees.data) {
      if (e.shift.trim().isNotEmpty) set.add(e.shift.trim());
    }
    return set.toList();
  }

  List<String> _distinctBloodGroups(List<HrStaffEmployeeModel> list) {
    final set = <String>{'All Groups'};
    for (final e in list) {
      if (e.bloodGroup.trim().isNotEmpty) set.add(e.bloodGroup.trim());
    }
    return set.toList();
  }

  Future<void> _exportStaffCsv(List<HrStaffEmployeeModel> list) async {
    if (list.isEmpty) {
      AppSnackbar.show(
        context,
        'No staff records available to export.',
        type: SnackType.warning,
      );
      return;
    }
    final csv = buildHrStaffCsv(list);
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    AppSnackbar.show(
      context,
      'Exported ${list.length} staff record(s) to CSV (sensitive PAN/PF/Bank fields excluded).',
      type: SnackType.success,
    );
  }

  void _openOnboardStaffDialog(HrStaffState hrState) {
    final availableShifts = hrState.employees.data
        .map((e) => e.shift.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => OnboardStaffEmployeeDialog(
        availableShifts: availableShifts,
        onSubmit: (payload) async {
          await ref
              .read(hrStaffStateProvider.notifier)
              .createEmployee(payload);
          if (mounted) {
            AppSnackbar.show(
              context,
              'Staff employee onboarded successfully.',
              type: SnackType.success,
            );
          }
        },
      ),
    );
  }

  void _openEditEmployeeDialog(
    HrStaffState hrState,
    HrStaffEmployeeModel emp,
  ) {
    final availableShifts = hrState.employees.data
        .map((e) => e.shift.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => OnboardStaffEmployeeDialog(
        existingEmployee: emp,
        availableShifts: availableShifts,
        onSubmit: (payload) async {
          await ref
              .read(hrStaffStateProvider.notifier)
              .updateEmployee(emp.id, payload);
          if (mounted) {
            AppSnackbar.show(
              context,
              'Updated ${emp.name} profile.',
              type: SnackType.success,
            );
          }
        },
        onDelete: () async {
          await ref.read(hrStaffStateProvider.notifier).deleteEmployee(emp.id);
          if (mounted) {
            AppSnackbar.show(
              context,
              'Removed ${emp.name} from staff roster.',
              type: SnackType.success,
            );
          }
        },
      ),
    );
  }

  void _openFileAppraisalDialog(
    HrStaffState hrState, {
    HrStaffEmployeeModel? initialEmployee,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => FileAppraisalReviewDialog(
        employees: hrState.employees.data,
        initialEmployee: initialEmployee,
        onSubmit: ({
          required String employeeId,
          required double rating,
          required String reviewNotes,
          double? kpiScore,
          String? reviewPeriod,
        }) async {
          await ref.read(hrStaffStateProvider.notifier).submitPerformanceReview(
                employeeId: employeeId,
                rating: rating,
                reviewNotes: reviewNotes,
                kpiScore: kpiScore,
                reviewPeriod: reviewPeriod,
              );
          if (mounted) {
            AppSnackbar.show(
              context,
              'Performance review saved.',
              type: SnackType.success,
            );
          }
        },
      ),
    );
  }

  void _openLodgeClaimDialog(HrStaffState hrState) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => LodgeStaffClaimDialog(
        employees: hrState.employees.data,
        onSubmit: (payload) async {
          await ref.read(hrStaffStateProvider.notifier).createClaim(payload);
          if (mounted) {
            AppSnackbar.show(
              context,
              'Staff reimbursement claim submitted.',
              type: SnackType.success,
            );
          }
        },
      ),
    );
  }

  void _openEditRosterDialog(HrStaffState hrState, HrStaffEmployeeModel emp) {
    final availableShifts = hrState.employees.data
        .map((e) => e.shift.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => EditRosterQuotaDialog(
        employee: emp,
        availableShifts: availableShifts,
        onSubmit: (payload) async {
          await ref.read(hrStaffStateProvider.notifier).updateRosterAndLeaves(
                employeeId: emp.id,
                payload: payload,
              );
          if (mounted) {
            AppSnackbar.show(
              context,
              'Updated shift & leave quota for ${emp.name}.',
              type: SnackType.success,
            );
          }
        },
      ),
    );
  }

  Future<void> _handlePunchAttendance(
    HrStaffEmployeeModel emp,
    String type,
  ) async {
    try {
      await ref.read(hrStaffStateProvider.notifier).punchAttendance(
            employeeId: emp.id,
            type: type,
          );
      if (mounted) {
        AppSnackbar.show(
          context,
          'Recorded punch ${type.toUpperCase()} for ${emp.name}.',
          type: SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(context, e.toString(), type: SnackType.error);
      }
    }
  }

  HrAttendanceLogModel? _attendanceForEmployee(
    HrStaffState hrState,
    HrStaffEmployeeModel emp,
  ) {
    for (final log in hrState.attendanceLogs.data) {
      if (log.employeeId == emp.id || log.employeeId == emp.empId) {
        return log;
      }
    }
    return null;
  }

  Future<void> _pickAttendanceDate(HrStaffState hrState) async {
    final current = DateTime.tryParse(hrState.selectedAttendanceDate) ??
        DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && mounted) {
      await ref
          .read(hrStaffStateProvider.notifier)
          .fetchAttendanceForDate(formatLocalYyyyMmDd(picked));
    }
  }

  Future<void> _handleApproveClaim(HrStaffClaimModel claim) async {
    try {
      await ref.read(hrStaffStateProvider.notifier).approveClaim(claim.id);
      if (mounted) {
        AppSnackbar.show(
          context,
          'Claim ${claim.claimId} approved.',
          type: SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(context, e.toString(), type: SnackType.error);
      }
    }
  }

  Future<void> _handleRejectClaim(HrStaffClaimModel claim) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reject Claim ${claim.claimId}'),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(
            labelText: 'Rejection Reason',
            hintText: 'Enter reason for declining claim...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(reasonCtrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Reject Claim'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (reason == null || !mounted) return;
    try {
      await ref
          .read(hrStaffStateProvider.notifier)
          .rejectClaim(claim.id, reason: reason);
      if (mounted) {
        AppSnackbar.show(
          context,
          'Claim ${claim.claimId} rejected.',
          type: SnackType.info,
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(context, e.toString(), type: SnackType.error);
      }
    }
  }

  Future<void> _handlePayClaim(HrStaffClaimModel claim) async {
    String selectedMode = 'Bank Transfer';
    final confirmedMode = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: Text('Settle Claim ${claim.claimId}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pay ${formatHrInr(claim.amount)} to ${claim.employeeName}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedMode,
                decoration: const InputDecoration(labelText: 'Payment Mode'),
                items: const [
                  DropdownMenuItem(
                    value: 'Bank Transfer',
                    child: Text('Bank Transfer'),
                  ),
                  DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                  DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'Cheque', child: Text('Cheque')),
                ],
                onChanged: (v) {
                  if (v != null) setModalState(() => selectedMode = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(selectedMode),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF065F46),
                foregroundColor: Colors.white,
              ),
              child: const Text('Confirm Settlement'),
            ),
          ],
        ),
      ),
    );
    if (confirmedMode == null || !mounted) return;
    try {
      await ref
          .read(hrStaffStateProvider.notifier)
          .payClaim(claim.id, paymentMode: confirmedMode);
      if (mounted) {
        AppSnackbar.show(
          context,
          'Claim ${claim.claimId} settled via $confirmedMode.',
          type: SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(context, e.toString(), type: SnackType.error);
      }
    }
  }

  Future<void> _handleDeleteClaim(HrStaffClaimModel claim) async {
    try {
      await ref.read(hrStaffStateProvider.notifier).deleteClaim(claim.id);
      if (mounted) {
        AppSnackbar.show(
          context,
          'Claim ${claim.claimId} deleted.',
          type: SnackType.info,
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(context, e.toString(), type: SnackType.error);
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  // MAIN BUILD
  // ═══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final hrState = ref.watch(hrStaffStateProvider);
    final isMobile = MediaQuery.of(context).size.width < 900;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: isMobile ? _buildMobileView(hrState) : _buildDesktopView(hrState),
    );
  }

  Widget _buildDesktopView(HrStaffState hrState) {
    final filteredEmployees = _filterEmployees(hrState);
    final filteredClaims = _filterClaims(hrState);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopHeader(hrState, filteredEmployees),
          const SizedBox(height: 18),
          if (hrState.employees.hasError && hrState.employees.data.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _buildErrorBanner(
                hrState.employees.error ?? 'Failed to refresh staff records.',
              ),
            ),
          _buildSummaryCards(hrState),
          const SizedBox(height: 20),
          _buildTabsNavigationBar(),
          const SizedBox(height: 18),
          if (_activeTab == 0)
            _buildEmployeeProfilesTab(hrState, filteredEmployees)
          else if (_activeTab == 1)
            _buildLeavesShiftsTab(hrState, filteredEmployees)
          else if (_activeTab == 2)
            _buildAppraisalsTab(hrState, filteredEmployees)
          else
            _buildReimbursementsTab(hrState, filteredClaims),
        ],
      ),
    );
  }

  Widget _buildMobileView(HrStaffState hrState) {
    final filteredEmployees = _filterEmployees(hrState);
    final filteredClaims = _filterClaims(hrState);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        LucideIcons.users,
                        size: 20,
                        color: Color(0xFF065F46),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'HR Staff & Employees Database',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => ref
                          .read(hrStaffStateProvider.notifier)
                          .refreshAll(activeTabIndex: _activeTab),
                      icon: const Icon(LucideIcons.refreshCw, size: 17),
                      tooltip: 'Refresh Staff Data',
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      onPressed: () => _exportStaffCsv(filteredEmployees),
                      icon: const Icon(LucideIcons.download, size: 17),
                      tooltip: 'Download Staff (CSV)',
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Central staff directory, payroll structure, leave rosters, appraisals & travel reimbursements.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(child: _buildHeroSummary(hrState)),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        SliverPersistentHeader(
          pinned: true,
          delegate: _StickyTabNavDelegate(
            height: 52,
            child: Container(
              color: AppColors.background,
              alignment: Alignment.centerLeft,
              child: _buildMobileTabNav(),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hrState.employees.hasError)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildErrorBanner(
                      hrState.employees.error ??
                          'Could not load staff profiles.',
                    ),
                  ),
                if (_activeTab == 0) ...[
                  _buildMobileSearchAndFilters(hrState),
                  const SizedBox(height: 10),
                  _buildMobileStaffDirectoryCardList(hrState, filteredEmployees),
                ] else if (_activeTab == 1) ...[
                  _buildMobileLeavesSection(hrState, filteredEmployees),
                ] else if (_activeTab == 2) ...[
                  _buildMobileAppraisalsSection(hrState, filteredEmployees),
                ] else ...[
                  _buildMobileReimbursementsSection(hrState, filteredClaims),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // HERO & MOBILE SUMMARY
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildHeroSummary(HrStaffState hrState) {
    final s = hrState.summary;
    final pendingClaims =
        hrState.claims.data.where((c) => c.isPending).length;
    final ratingDisplay = s.averageRating != null
        ? '${s.averageRating!.toStringAsFixed(1)} / 5.0'
        : 'Unrated';

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      padding: const EdgeInsets.all(16),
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
              Expanded(
                child: Text(
                  'HR WORKFORCE & PAYROLL',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.85),
                    letterSpacing: 1.2,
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
                      decoration: BoxDecoration(
                        color: hrState.employees.hasError
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFF4ADE80),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      hrState.branchScope,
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
              _buildHeroActionButton(
                label: 'Onboard Staff Employee',
                icon: LucideIcons.userPlus,
                onPressed: () => _openOnboardStaffDialog(hrState),
                isPrimary: true,
              ),
              _buildHeroActionButton(
                label: 'File Appraisal Review',
                icon: LucideIcons.award,
                onPressed: () => _openFileAppraisalDialog(hrState),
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
                _buildHeroKpiChip('ACTIVE HEADCOUNT', '${s.activeHeadcount} Staff'),
                const SizedBox(width: 8),
                _buildHeroKpiChip(
                  'MONTHLY PAYROLL',
                  SafeCurrencyFormatter.formatIndian(
                    s.monthlyBasicPayroll,
                    compact: true,
                  ),
                ),
                const SizedBox(width: 8),
                _buildHeroKpiChip('WORKFORCE RATING', ratingDisplay),
                const SizedBox(width: 8),
                _buildHeroKpiChip('PENDING CLAIMS', '$pendingClaims Claims'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroActionButton({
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
                : Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isPrimary
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: isPrimary ? const Color(0xFF0F172A) : Colors.white,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isPrimary ? const Color(0xFF0F172A) : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroKpiChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.75),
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
      (label: 'Employee Profiles', icon: LucideIcons.user),
      (label: 'Leaves & Shifts Rosters', icon: LucideIcons.calendarDays),
      (label: 'Performance Appraisals', icon: LucideIcons.award),
      (label: 'Staff Reimbursements', icon: LucideIcons.receipt),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final tab = tabs[index];
          final isSelected = _activeTab == index;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    tab.icon,
                    size: 13,
                    color: isSelected
                        ? Colors.white
                        : const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    tab.label,
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFF334155),
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w600,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
              selected: isSelected,
              onSelected: (_) => _setActiveTab(index),
              selectedColor: const Color(0xFF0F172A),
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              elevation: isSelected ? 2 : 0,
              pressElevation: 1,
              showCheckmark: false,
            ),
          );
        }),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // DESKTOP HEADER & KPI SUMMARY CARDS
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildTopHeader(
    HrStaffState hrState,
    List<HrStaffEmployeeModel> filteredEmployees,
  ) {
    final titleRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFA7F3D0)),
          ),
          child: const Icon(
            LucideIcons.users,
            size: 24,
            color: Color(0xFF065F46),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'HR Staff & Employees Database',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Manage whole workforce life cycle: Central Profiles database, Employment designations, Payroll PF/ESI bank accounts, Leaves, Shifts, & Appraisal Reviews (${hrState.branchScope}).',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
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
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: hrState.employees.isLoading
              ? null
              : () => ref
                  .read(hrStaffStateProvider.notifier)
                  .refreshAll(activeTabIndex: _activeTab),
          icon: const Icon(LucideIcons.refreshCw, size: 15),
          label: const Text('Refresh'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF334155),
            side: const BorderSide(color: Color(0xFFCBD5E1)),
            backgroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _exportStaffCsv(filteredEmployees),
          icon: const Icon(LucideIcons.download, size: 15),
          label: const Text('Download Staff (CSV)'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF334155),
            side: const BorderSide(color: Color(0xFFCBD5E1)),
            backgroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _openFileAppraisalDialog(hrState),
          icon: const Icon(LucideIcons.award, size: 15),
          label: const Text('File Appraisal Review'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF7E22CE),
            side: const BorderSide(color: Color(0xFFD8B4FE)),
            backgroundColor: const Color(0xFFFAF5FF),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        ElevatedButton.icon(
          onPressed: () => _openOnboardStaffDialog(hrState),
          icon: const Icon(LucideIcons.userPlus, size: 16),
          label: const Text('Onboard Staff Employee'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF065F46),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1180) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: titleRow),
              const SizedBox(width: 16),
              Expanded(
                flex: 6,
                child: Align(
                  alignment: Alignment.topRight,
                  child: actionButtons,
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            titleRow,
            const SizedBox(height: 14),
            actionButtons,
          ],
        );
      },
    );
  }

  Widget _buildSummaryCards(HrStaffState hrState) {
    final s = hrState.summary;
    final cards = [
      _KpiCardData(
        label: 'TOTAL ACTIVE HEADCOUNT',
        valueWidget: Text(
          '${s.activeHeadcount} Employees',
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        subtitle: hrState.employees.isLoading
            ? 'Loading staff directory...'
            : '${hrState.employees.data.length} total registered profile(s)',
        accentColor: const Color(0xFF16A34A),
        icon: LucideIcons.users,
      ),
      _KpiCardData(
        label: 'MONTHLY BASIC PAYROLL',
        valueWidget: SafeCurrencyText(
          amount: s.monthlyBasicPayroll,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        subtitle: 'Sum of active staff base_salary',
        accentColor: const Color(0xFF2563EB),
        icon: LucideIcons.indianRupee,
      ),
      _KpiCardData(
        label: 'WORKFORCE PERFORMANCE',
        valueWidget: Text(
          s.averageRating != null
              ? '${s.averageRating!.toStringAsFixed(1)} / 5.0'
              : 'Unrated',
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        subtitle: s.ratedStaffCount > 0
            ? 'Average across ${s.ratedStaffCount} reviewed staff'
            : 'No appraisals recorded yet',
        accentColor: const Color(0xFF9333EA),
        icon: LucideIcons.star,
      ),
      _KpiCardData(
        label: 'ASSIGNED SHIFTS',
        valueWidget: Text(
          '${s.assignedShiftsCount} Assigned',
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        subtitle: s.uniqueShiftTypesCount > 0
            ? '${s.uniqueShiftTypesCount} active shift schedule(s)'
            : 'No shift schedules assigned',
        accentColor: const Color(0xFFD97706),
        icon: LucideIcons.clock,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1000 ? 4 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: 136,
          ),
          itemCount: cards.length,
          itemBuilder: (_, idx) {
            final c = cards[idx];
            return AppCard(
              padding: EdgeInsets.zero,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(height: 3, color: c.accentColor),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    c.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF64748B),
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  c.valueWidget,
                                  const SizedBox(height: 4),
                                  Text(
                                    c.subtitle,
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
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: c.accentColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                c.icon,
                                size: 17,
                                color: c.accentColor,
                              ),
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

  Widget _buildTabsNavigationBar() {
    final tabs = [
      _TabConfig(
        title: 'Employee Profiles',
        icon: LucideIcons.user,
        activeColor: const Color(0xFF065F46),
      ),
      _TabConfig(
        title: 'Leaves & Shifts Rosters',
        icon: LucideIcons.calendarDays,
        activeColor: const Color(0xFF2563EB),
      ),
      _TabConfig(
        title: 'Performance Appraisals',
        icon: LucideIcons.award,
        activeColor: const Color(0xFF7E22CE),
      ),
      _TabConfig(
        title: 'Staff Reimbursements',
        icon: LucideIcons.receipt,
        activeColor: const Color(0xFFD97706),
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(tabs.length, (i) {
          final t = tabs[i];
          final active = _activeTab == i;
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: InkWell(
              onTap: () => _setActiveTab(i),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: active ? t.activeColor : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: active ? t.activeColor : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      t.icon,
                      size: 15,
                      color: active ? Colors.white : const Color(0xFF475569),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      t.title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : const Color(0xFF334155),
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

  // ═══════════════════════════════════════════════════════════════════
  // TAB 0: EMPLOYEE PROFILES (DESKTOP)
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildEmployeeProfilesTab(
    HrStaffState hrState,
    List<HrStaffEmployeeModel> filtered,
  ) {
    final currentYear = DateTime.now().year;
    final depts = _distinctDepartments(hrState.employees.data);
    final shifts = _distinctShifts(hrState);
    final bloodGroups = _distinctBloodGroups(hrState.employees.data);

    final effDept =
        depts.contains(_selectedDepartment) ? _selectedDepartment : 'All Departments';
    final effShift =
        shifts.contains(_selectedShiftFilter) ? _selectedShiftFilter : 'All Shifts';
    final effBlood = bloodGroups.contains(_selectedBloodGroup)
        ? _selectedBloodGroup
        : 'All Groups';

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 310,
                child: _buildSearchBox(
                  controller: _searchController,
                  hint: 'Search by Name, Emp ID, Email, or Phone...',
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),
              _buildFilterDropdown(
                value: effDept,
                items: depts,
                onChanged: (v) {
                  if (v != null) setState(() => _selectedDepartment = v);
                },
              ),
              _buildFilterDropdown(
                value: effShift,
                items: shifts,
                onChanged: (v) {
                  if (v != null) setState(() => _selectedShiftFilter = v);
                },
              ),
              _buildFilterDropdown(
                value: effBlood,
                items: bloodGroups,
                onChanged: (v) {
                  if (v != null) setState(() => _selectedBloodGroup = v);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              'All Staff',
              'Rating >= 4.0',
              'Night Shift',
              'Joined in $currentYear',
            ].map((chip) {
              final selected = _quickFilter == chip;
              return ChoiceChip(
                label: Text(chip),
                selected: selected,
                onSelected: (_) => setState(() => _quickFilter = chip),
                selectedColor: const Color(0xFF065F46),
                backgroundColor: const Color(0xFFF8FAFC),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : const Color(0xFF475569),
                ),
                showCheckmark: false,
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          if (hrState.employees.isLoading && hrState.employees.data.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (hrState.employees.hasError && hrState.employees.data.isEmpty)
            _buildEmptyOrErrorBox(
              icon: LucideIcons.triangleAlert,
              title: 'Unable to fetch staff directory',
              subtitle: hrState.employees.error ?? 'Unknown error occurred.',
              actionLabel: 'Retry Fetch',
              onAction: () => ref
                  .read(hrStaffStateProvider.notifier)
                  .refreshAll(activeTabIndex: 0),
            )
          else if (filtered.isEmpty)
            _buildEmptyOrErrorBox(
              icon: LucideIcons.users,
              title: hrState.employees.data.isEmpty
                  ? 'No staff members registered yet'
                  : 'No staff match the active search or filters',
              subtitle: hrState.employees.data.isEmpty
                  ? 'Onboard your first employee for ${hrState.branchScope} to populate profiles, payroll, rosters, and claims.'
                  : 'Clear filters or refine your search criteria.',
              actionLabel: hrState.employees.data.isEmpty
                  ? 'Onboard Staff Employee'
                  : 'Clear Filters',
              onAction: hrState.employees.data.isEmpty
                  ? () => _openOnboardStaffDialog(hrState)
                  : () {
                      setState(() {
                        _searchController.clear();
                        _searchQuery = '';
                        _selectedDepartment = 'All Departments';
                        _selectedShiftFilter = 'All Shifts';
                        _selectedBloodGroup = 'All Groups';
                        _quickFilter = 'All Staff';
                      });
                    },
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 980),
                child: DataTable(
                  headingRowColor:
                      WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                  columnSpacing: 22,
                  dataRowMinHeight: 68,
                  dataRowMaxHeight: 82,
                  columns: const [
                    DataColumn(label: _TableHeaderText('EMPLOYEE & ID')),
                    DataColumn(label: _TableHeaderText('ROLE & DEPT')),
                    DataColumn(label: _TableHeaderText('CONTACT')),
                    DataColumn(label: _TableHeaderText('PERSONAL & JOINING')),
                    DataColumn(label: _TableHeaderText('SALARY / PAYROLL')),
                    DataColumn(label: _TableHeaderText('STATUS')),
                    DataColumn(label: _TableHeaderText('ACTIONS')),
                  ],
                  rows: filtered.map((emp) {
                    return DataRow(
                      cells: [
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 17,
                                backgroundColor: const Color(0xFF064E3B),
                                child: Text(
                                  emp.name.isNotEmpty
                                      ? emp.name[0].toUpperCase()
                                      : 'S',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    emp.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    'ID: ${emp.empId}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                emp.displayDesignation,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                emp.displayDepartment,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                emp.displayPhone,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                  color: Color(0xFF065F46),
                                ),
                              ),
                              Text(
                                emp.displayEmail,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Joined: ${emp.displayJoiningDate}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF334155),
                                ),
                              ),
                              Text(
                                '${emp.displayGender} • Blood: ${emp.displayBloodGroup}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                emp.hasSalary
                                    ? '${formatHrInr(emp.baseSalary)} /mo'
                                    : 'Not set',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              if (emp.panNumber.isNotEmpty)
                                Text(
                                  'PAN: ${emp.maskedPan}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        DataCell(
                          _StatusPill(
                            text: emp.status.toUpperCase(),
                            bgColor: emp.isActive
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFFEE2E2),
                            fgColor: emp.isActive
                                ? const Color(0xFF166534)
                                : const Color(0xFF991B1B),
                          ),
                        ),
                        DataCell(
                          IconButton(
                            onPressed: () =>
                                _openEditEmployeeDialog(hrState, emp),
                            icon: const Icon(
                              LucideIcons.pencil,
                              size: 16,
                              color: Color(0xFF475569),
                            ),
                            tooltip: 'Edit Employee Profile',
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // TAB 1: LEAVES & SHIFTS ROSTERS (DESKTOP)
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildLeavesShiftsTab(
    HrStaffState hrState,
    List<HrStaffEmployeeModel> employees,
  ) {
    final attendance = hrState.attendanceLogs;
    final dateLabel = hrState.selectedAttendanceDate.isNotEmpty
        ? hrState.selectedAttendanceDate
        : formatLocalYyyyMmDd(DateTime.now());

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Leaves Balance, Pays & Assigned Roster Shifts',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Manage per-employee shift schedules, leave allocations, and daily attendance punches.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _pickAttendanceDate(hrState),
                icon: const Icon(LucideIcons.calendar, size: 15),
                label: Text('Attendance: $dateLabel'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF2563EB),
                  side: const BorderSide(color: Color(0xFFBFDBFE)),
                  backgroundColor: const Color(0xFFEFF6FF),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              _InfoChipCard(
                icon: LucideIcons.fingerprint,
                title: 'Attendance ($dateLabel)',
                value: attendance.endpointUnavailable
                    ? 'Attendance endpoint unavailable on server'
                    : '${attendance.data.length} punched log(s)',
                color: const Color(0xFF059669),
              ),
              _InfoChipCard(
                icon: LucideIcons.clock,
                title: 'Assigned Shifts',
                value:
                    '${hrState.summary.assignedShiftsCount} / ${hrState.summary.activeHeadcount} staff assigned',
                color: const Color(0xFF2563EB),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (employees.isEmpty)
            _buildEmptyOrErrorBox(
              icon: LucideIcons.calendarDays,
              title: 'No employees to display in shift roster',
              subtitle:
                  'Employees loaded from GET /staffing/employees will appear here with real leave balances, shifts, and attendance punches.',
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 960),
                child: DataTable(
                  headingRowColor:
                      WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                  columns: const [
                    DataColumn(label: _TableHeaderText('EMPLOYEE')),
                    DataColumn(label: _TableHeaderText('ASSIGNED SHIFT')),
                    DataColumn(label: _TableHeaderText('BASIC SALARY')),
                    DataColumn(label: _TableHeaderText('LEAVE BALANCES')),
                    DataColumn(label: _TableHeaderText('ATTENDANCE TODAY')),
                    DataColumn(label: _TableHeaderText('ACTIONS')),
                  ],
                  rows: employees.map((emp) {
                    final leaveSummary = emp.hasLeaveBalance
                        ? 'P:${emp.paidLeaveBalance ?? 0}  S:${emp.sickLeaveBalance ?? 0}  C:${emp.casualLeaveBalance ?? 0}'
                        : 'Not configured';
                    final log = _attendanceForEmployee(hrState, emp);
                    final logSummary = log == null
                        ? 'Not punched'
                        : '${log.status.isNotEmpty ? log.status.toUpperCase() : 'PUNCHED'}'
                            '${log.punchIn.isNotEmpty ? ' • In ${log.punchIn}' : ''}'
                            '${log.punchOut.isNotEmpty ? ' / Out ${log.punchOut}' : ''}';

                    return DataRow(
                      cells: [
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                emp.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF065F46),
                                ),
                              ),
                              Text(
                                emp.empId,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        DataCell(
                          _StatusPill(
                            text: emp.displayShift,
                            bgColor: const Color(0xFFDCFCE7),
                            fgColor: const Color(0xFF065F46),
                          ),
                        ),
                        DataCell(
                          Text(
                            emp.hasSalary
                                ? '${formatHrInr(emp.baseSalary)} /mo'
                                : 'Not set',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(Text(leaveSummary)),
                        DataCell(
                          Text(
                            logSummary,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: log != null
                                  ? const Color(0xFF065F46)
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                        DataCell(
                          Wrap(
                            spacing: 6,
                            children: [
                              TextButton.icon(
                                onPressed: hrState.isSubmitting
                                    ? null
                                    : () => _handlePunchAttendance(emp, 'in'),
                                icon: const Icon(LucideIcons.logIn, size: 13),
                                label: const Text('In'),
                              ),
                              TextButton.icon(
                                onPressed: hrState.isSubmitting
                                    ? null
                                    : () => _handlePunchAttendance(emp, 'out'),
                                icon: const Icon(LucideIcons.logOut, size: 13),
                                label: const Text('Out'),
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    _openEditRosterDialog(hrState, emp),
                                icon: const Icon(LucideIcons.pencil, size: 14),
                                label: const Text('Edit Roster'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // TAB 2: PERFORMANCE APPRAISALS (DESKTOP)
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildAppraisalsTab(
    HrStaffState hrState,
    List<HrStaffEmployeeModel> employees,
  ) {
    final s = hrState.summary;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Personnel Appraisal & Rating scorecard',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Track KPI scores, appraisal ratings (1.0 - 5.0), and manager feedback via PATCH /staffing/employees/:id/performance.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _openFileAppraisalDialog(hrState),
                icon: const Icon(LucideIcons.star, size: 15),
                label: const Text('File Appraisal Review'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7E22CE),
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _InfoChipCard(
                icon: LucideIcons.award,
                title: 'Workforce Average Rating',
                value: s.averageRating != null
                    ? '${s.averageRating!.toStringAsFixed(1)} / 5.0 (${s.ratedStaffCount} rated)'
                    : 'No employees rated yet',
                color: const Color(0xFF7E22CE),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (employees.isEmpty)
            _buildEmptyOrErrorBox(
              icon: LucideIcons.award,
              title: 'No staff profiles available for appraisal',
              subtitle:
                  'Onboard employees first before filing performance reviews.',
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 920),
                child: DataTable(
                  headingRowColor:
                      WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                  dataRowMinHeight: 62,
                  dataRowMaxHeight: 76,
                  columns: const [
                    DataColumn(label: _TableHeaderText('EMPLOYEE')),
                    DataColumn(label: _TableHeaderText('RATING')),
                    DataColumn(label: _TableHeaderText('KPI SCORE')),
                    DataColumn(label: _TableHeaderText('REVIEW DATE & NOTES')),
                    DataColumn(label: _TableHeaderText('ACTIONS')),
                  ],
                  rows: employees.map((emp) {
                    final ratingText = emp.hasPerformanceRating
                        ? '★ ${emp.performanceRating!.toStringAsFixed(1)} / 5.0'
                        : 'Unrated';
                    final kpiVal = emp.kpiScore;
                    return DataRow(
                      cells: [
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                emp.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF065F46),
                                ),
                              ),
                              Text(
                                emp.displayDesignation,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        DataCell(
                          Text(
                            ratingText,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: emp.hasPerformanceRating
                                  ? const Color(0xFF7E22CE)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                        DataCell(
                          kpiVal != null
                              ? SizedBox(
                                  width: 140,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${kpiVal.toStringAsFixed(0)}%',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: Color(0xFF16A34A),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      LinearProgressIndicator(
                                        value: (kpiVal / 100.0).clamp(0.0, 1.0),
                                        minHeight: 6,
                                        backgroundColor:
                                            const Color(0xFFE2E8F0),
                                        valueColor:
                                            const AlwaysStoppedAnimation(
                                          Color(0xFF16A34A),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const Text(
                                  'N/A',
                                  style: TextStyle(color: Color(0xFF94A3B8)),
                                ),
                        ),
                        DataCell(
                          SizedBox(
                            width: 260,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (emp.lastReviewDate.isNotEmpty)
                                  Text(
                                    'Reviewed: ${emp.lastReviewDate}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                Text(
                                  emp.reviewNotes.isNotEmpty
                                      ? emp.reviewNotes
                                      : 'No review comments recorded yet.',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          TextButton.icon(
                            onPressed: () => _openFileAppraisalDialog(
                              hrState,
                              initialEmployee: emp,
                            ),
                            icon: const Icon(LucideIcons.star, size: 14),
                            label: const Text('Update Review'),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // TAB 3: STAFF REIMBURSEMENTS (DESKTOP)
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildReimbursementsTab(
    HrStaffState hrState,
    List<HrStaffClaimModel> claims,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Employee Reimbursements & Travel claims',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Review out-of-pocket expenses, approve or reject with reasons, and settle payments cleanly.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _openLodgeClaimDialog(hrState),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: const Text('Lodge Staff Claim'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7E22CE),
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 300,
                child: _buildSearchBox(
                  controller: _claimSearchController,
                  hint: 'Search Claim ID, Employee, Purpose...',
                  onChanged: (v) => setState(() => _claimSearchQuery = v),
                ),
              ),
              _buildFilterDropdown(
                value: _selectedClaimStatus,
                items: const [
                  'All Claims',
                  'UNDER REVIEW',
                  'APPROVED',
                  'PAID',
                  'REJECTED',
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _selectedClaimStatus = v);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (hrState.claims.isLoading && hrState.claims.data.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (hrState.claims.hasError && hrState.claims.data.isEmpty)
            _buildEmptyOrErrorBox(
              icon: LucideIcons.triangleAlert,
              title: 'Failed to load staff claims',
              subtitle: hrState.claims.error ?? 'Unable to fetch /expenses/claims.',
              actionLabel: 'Retry',
              onAction: () => ref
                  .read(hrStaffStateProvider.notifier)
                  .refreshAll(activeTabIndex: 3),
            )
          else if (claims.isEmpty)
            _buildEmptyOrErrorBox(
              icon: LucideIcons.receipt,
              title: 'No staff reimbursement claims found',
              subtitle:
                  'Claims submitted via Lodge Staff Claim will appear here for approval and settlement.',
              actionLabel: 'Lodge Staff Claim',
              onAction: () => _openLodgeClaimDialog(hrState),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 940),
                child: DataTable(
                  headingRowColor:
                      WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                  dataRowMinHeight: 62,
                  dataRowMaxHeight: 78,
                  columns: const [
                    DataColumn(label: _TableHeaderText('CLAIM ID')),
                    DataColumn(label: _TableHeaderText('EMPLOYEE')),
                    DataColumn(label: _TableHeaderText('PURPOSE & DATE')),
                    DataColumn(label: _TableHeaderText('RECEIPT / PROOF')),
                    DataColumn(label: _TableHeaderText('AMOUNT')),
                    DataColumn(label: _TableHeaderText('STATUS')),
                    DataColumn(label: _TableHeaderText('ACTIONS')),
                  ],
                  rows: claims.map((c) {
                    final busy = hrState.isClaimProcessing(c.id);
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            c.claimId,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            c.employeeName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF065F46),
                            ),
                          ),
                        ),
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.description.isNotEmpty
                                    ? c.description
                                    : 'Expense claim',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                              Text(
                                c.date.isNotEmpty
                                    ? '${c.date} ${c.time}'.trim()
                                    : 'Date not provided',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        DataCell(
                          Text(
                            c.receipt.isNotEmpty ? c.receipt : 'No receipt ref',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            formatHrInr(c.amount),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF16A34A),
                            ),
                          ),
                        ),
                        DataCell(_buildClaimStatusBadge(c)),
                        DataCell(_buildClaimActionsRow(c, busy)),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildClaimStatusBadge(HrStaffClaimModel c) {
    if (c.isPaid) {
      return const _StatusPill(
        text: 'PAID',
        bgColor: Color(0xFFDCFCE7),
        fgColor: Color(0xFF166534),
      );
    }
    if (c.isApproved) {
      return const _StatusPill(
        text: 'APPROVED',
        bgColor: Color(0xFFDBEAFE),
        fgColor: Color(0xFF1D4ED8),
      );
    }
    if (c.isRejected) {
      return const _StatusPill(
        text: 'REJECTED',
        bgColor: Color(0xFFFEE2E2),
        fgColor: Color(0xFF991B1B),
      );
    }
    return _StatusPill(
      text: c.status,
      bgColor: const Color(0xFFFEF3C7),
      fgColor: const Color(0xFFB45309),
    );
  }

  Widget _buildClaimActionsRow(HrStaffClaimModel c, bool busy) {
    if (busy) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    return Wrap(
      spacing: 6,
      children: [
        if (c.isPending) ...[
          TextButton(
            onPressed: () => _handleApproveClaim(c),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF166534),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Approve'),
          ),
          TextButton(
            onPressed: () => _handleRejectClaim(c),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFDC2626),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Reject'),
          ),
        ] else if (c.isApproved) ...[
          ElevatedButton(
            onPressed: () => _handlePayClaim(c),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF065F46),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Pay', style: TextStyle(fontSize: 12)),
          ),
        ] else if (c.isPaid && c.paymentMode.isNotEmpty) ...[
          Text(
            c.paymentMode,
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
        ],
        if (!c.isPaid)
          IconButton(
            onPressed: () => _handleDeleteClaim(c),
            icon: const Icon(
              LucideIcons.trash2,
              size: 15,
              color: Color(0xFF94A3B8),
            ),
            tooltip: 'Delete Claim',
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // MOBILE TAB BODIES (ZERO OVERFLOW FOR <= 360dp SCREENS)
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildMobileSearchAndFilters(HrStaffState hrState) {
    final currentYear = DateTime.now().year;
    final depts = _distinctDepartments(hrState.employees.data);
    final effDept =
        depts.contains(_selectedDepartment) ? _selectedDepartment : 'All Departments';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          children: const [
            Text(
              'EMPLOYEE PROFILE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            Text(
              'PERSONAL INFO',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _buildSearchBox(
          controller: _searchController,
          hint: 'Search staff by Name, ID, Phone...',
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildFilterDropdown(
                value: effDept,
                items: depts,
                expand: true,
                onChanged: (v) {
                  if (v != null) setState(() => _selectedDepartment = v);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildFilterDropdown(
                value: [
                  'All Staff',
                  'Rating >= 4.0',
                  'Night Shift',
                  'Joined in $currentYear',
                ].contains(_quickFilter)
                    ? _quickFilter
                    : 'All Staff',
                items: [
                  'All Staff',
                  'Rating >= 4.0',
                  'Night Shift',
                  'Joined in $currentYear',
                ],
                expand: true,
                onChanged: (v) {
                  if (v != null) setState(() => _quickFilter = v);
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileStaffDirectoryCardList(
    HrStaffState hrState,
    List<HrStaffEmployeeModel> items,
  ) {
    if (hrState.employees.isLoading && items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: _buildEmptyOrErrorBox(
          icon: LucideIcons.users,
          title: hrState.employees.data.isEmpty
              ? 'No staff members found'
              : 'No employees match search/filters',
          subtitle: hrState.employees.data.isEmpty
              ? 'Tap Onboard Staff Employee to add team members.'
              : 'Try clearing filters or changing your search query.',
          actionLabel: hrState.employees.data.isEmpty
              ? 'Onboard Staff Employee'
              : null,
          onAction: hrState.employees.data.isEmpty
              ? () => _openOnboardStaffDialog(hrState)
              : null,
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final emp = items[index];
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.tableBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFF064E3B),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        emp.name.isNotEmpty
                            ? emp.name[0].toUpperCase()
                            : 'U',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          emp.name,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ID: ${emp.empId} • Joined: ${emp.displayJoiningDate}',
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
                  InkWell(
                    onTap: () => _openEditEmployeeDialog(hrState, emp),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        LucideIcons.pencil,
                        size: 15,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  Text(
                    emp.displayPhone,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF065F46),
                    ),
                  ),
                  const Text('•', style: TextStyle(color: Color(0xFF94A3B8))),
                  Text(
                    emp.displayEmail,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${emp.displayDesignation} (${emp.displayDepartment})',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF334155),
                    ),
                  ),
                  Text(
                    emp.displayBloodGroup,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ],
              ),
              if (emp.emergencyContactName.isNotEmpty ||
                  emp.address.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (emp.emergencyContactName.isNotEmpty)
                        Text(
                          'Emergency: ${emp.emergencyContactName} (${emp.emergencyContactPhone})',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF334155),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      if (emp.address.isNotEmpty)
                        Text(
                          emp.address,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildMobileLeavesSection(
    HrStaffState hrState,
    List<HrStaffEmployeeModel> items,
  ) {
    final dateLabel = hrState.selectedAttendanceDate.isNotEmpty
        ? hrState.selectedAttendanceDate
        : formatLocalYyyyMmDd(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Leaves Balance, Pays & Assigned Roster Shifts',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            TextButton(
              onPressed: () => _pickAttendanceDate(hrState),
              child: Text(
                dateLabel,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'No staff members found.',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final emp = items[index];
              final leaveText = emp.hasLeaveBalance
                  ? 'P:${emp.paidLeaveBalance ?? 0} S:${emp.sickLeaveBalance ?? 0} C:${emp.casualLeaveBalance ?? 0}'
                  : 'Not configured';
              final log = _attendanceForEmployee(hrState, emp);

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.tableBorder),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            emp.name,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF065F46),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _StatusPill(
                          text: emp.displayShift,
                          bgColor: const Color(0xFFDCFCE7),
                          fgColor: const Color(0xFF065F46),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'BASIC SALARY',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              Text(
                                emp.hasSalary
                                    ? '${formatHrInr(emp.baseSalary)} /mo'
                                    : 'Not set',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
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
                                'LEAVE BALANCE',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              Text(
                                leaveText,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Text(
                          log == null
                              ? 'Attendance: Not punched'
                              : 'Attendance: ${log.status.isNotEmpty ? log.status : 'Punched'} ${log.punchIn}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            OutlinedButton(
                              onPressed: hrState.isSubmitting
                                  ? null
                                  : () => _handlePunchAttendance(emp, 'in'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Punch In',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            OutlinedButton(
                              onPressed: hrState.isSubmitting
                                  ? null
                                  : () => _handlePunchAttendance(emp, 'out'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Punch Out',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _openEditRosterDialog(hrState, emp),
                              icon: const Icon(LucideIcons.pencil, size: 12),
                              label: const Text(
                                'Edit Roster',
                                style: TextStyle(fontSize: 11),
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ],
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
  }

  Widget _buildMobileAppraisalsSection(
    HrStaffState hrState,
    List<HrStaffEmployeeModel> items,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Personnel Appraisal & Rating scorecard',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => _openFileAppraisalDialog(hrState),
              icon: const Icon(LucideIcons.star, size: 14),
              label: const Text('Review'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'No appraisal records found.',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final emp = items[index];
              final kpi = emp.kpiScore ?? 0.0;
              final progressRatio = (kpi / 100.0).clamp(0.0, 1.0);
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.tableBorder),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            emp.name,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF065F46),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          emp.hasPerformanceRating
                              ? '★ ${emp.performanceRating!.toStringAsFixed(1)} / 5.0'
                              : 'Unrated',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF7E22CE),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (emp.kpiScore != null) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'KPI Targets Score',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          Text(
                            '${kpi.toStringAsFixed(0)}%',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF16A34A),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progressRatio,
                          minHeight: 6,
                          backgroundColor: const Color(0xFFE2E8F0),
                          valueColor: const AlwaysStoppedAnimation(
                            Color(0xFF16A34A),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      emp.reviewNotes.isNotEmpty
                          ? emp.reviewNotes
                          : 'No review comments recorded yet.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        onPressed: () => _openFileAppraisalDialog(
                          hrState,
                          initialEmployee: emp,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        child: const Text(
                          'Update Rating',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildMobileReimbursementsSection(
    HrStaffState hrState,
    List<HrStaffClaimModel> claims,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Employee Reimbursements & Travel claims',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => _openLodgeClaimDialog(hrState),
              icon: const Icon(LucideIcons.plus, size: 13),
              label: const Text(
                'Lodge Staff Claim',
                style: TextStyle(fontSize: 11.5),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7E22CE),
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (hrState.claims.isLoading && claims.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (claims.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'No staff reimbursement claims matching search/filters.',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: claims.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final claim = claims[index];
              final busy = hrState.isClaimProcessing(claim.id);
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.tableBorder),
                ),
                padding: const EdgeInsets.all(12),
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
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            claim.claimId,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        _buildClaimStatusBadge(claim),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      claim.employeeName,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF065F46),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      claim.description,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF334155),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${claim.date} • ${claim.receipt.isNotEmpty ? claim.receipt : 'No receipt'}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatHrInr(claim.amount),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF16A34A),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildClaimActionsRow(claim, busy),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // SMALL UI HELPERS
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildSearchBox({
    required TextEditingController controller,
    required String hint,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          prefixIcon: const Icon(
            LucideIcons.search,
            size: 15,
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
          contentPadding: const EdgeInsets.symmetric(vertical: 11),
        ),
      ),
    );
  }

  Widget _buildFilterDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    bool expand = false,
  }) {
    final safeValue = items.contains(value) ? value : items.first;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: safeValue,
          isExpanded: expand,
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 14,
            color: Color(0xFF64748B),
          ),
          items: items
              .map(
                (i) => DropdownMenuItem(
                  value: i,
                  child: Text(
                    i,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.triangleAlert,
            size: 16,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF991B1B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => ref
                .read(hrStaffStateProvider.notifier)
                .refreshAll(activeTabIndex: _activeTab),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyOrErrorBox({
    required IconData icon,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 22, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF065F46),
                foregroundColor: Colors.white,
              ),
              child: Text(actionLabel),
            ),
          ],
        ],
      ),
    );
  }
}

class _KpiCardData {
  final String label;
  final Widget valueWidget;
  final String subtitle;
  final Color accentColor;
  final IconData icon;

  const _KpiCardData({
    required this.label,
    required this.valueWidget,
    required this.subtitle,
    required this.accentColor,
    required this.icon,
  });
}

class _InfoChipCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;

  const _InfoChipCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String text;
  final Color bgColor;
  final Color fgColor;

  const _StatusPill({
    required this.text,
    required this.bgColor,
    required this.fgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: fgColor,
        ),
      ),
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
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: AppColors.darkText,
        letterSpacing: 0.3,
      ),
    );
  }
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

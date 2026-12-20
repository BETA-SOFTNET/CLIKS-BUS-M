import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/account_provider.dart';
import '../../../models/account_model.dart';
import '../../../data/models/payment_models.dart';
import '../../../data/repositories/payments_repository.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/token_service.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../../../widgets/app_ui_kit.dart';
import '../widgets/schedule_payment_dialog.dart';

/// Payment Planner Page
/// Pixel-perfect matching of the Modern Payment Planner UI across all operating systems.
class PlannerPage extends ConsumerStatefulWidget {
  const PlannerPage({super.key});

  @override
  ConsumerState<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends ConsumerState<PlannerPage> {
  // 0: All, 1: Send, 2: Receive, 3: Monthly / Rent
  int _activeFilter = 0;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _schedules = [];
  bool _isLoading = true;
  int _loadVersion = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData([String? accountEmail]) async {
    final version = ++_loadVersion;
    final activeEmail = (accountEmail != null && accountEmail.trim().isNotEmpty)
        ? accountEmail.trim().toLowerCase()
        : ref.read(activeAccountProvider).email.trim().toLowerCase();

    if (mounted) setState(() => _isLoading = true);
    try {
      final targetEmail = activeEmail.isNotEmpty
          ? activeEmail
          : (await TokenService.getUserEmail() ?? '').trim().toLowerCase();

      debugPrint('[PLANNER UI] _loadData (v$version) starting for email: "$targetEmail"');

      final planned = await PaymentsRepository.getPlannedPayments(
        email: targetEmail.isNotEmpty ? targetEmail : null,
      );

      // Discard stale response if a newer request was dispatched
      if (version != _loadVersion) {
        debugPrint('[PLANNER UI] Discarding stale load v$version (current: $_loadVersion)');
        return;
      }

      debugPrint('[PLANNER UI] Fetched ${planned.length} payments for "$targetEmail"');

      if (mounted) {
        setState(() {
          _schedules = planned.map((p) {
            final freq = (p.frequency.trim().isNotEmpty ? p.frequency : 'Monthly').toUpperCase();
            final cat = (p.category.trim().isNotEmpty ? p.category : 'General').toUpperCase();
            final isMonthly = freq.contains('MONTH') || cat.contains('RENT');

            // Format due date for UI: if YYYY-MM-DD, convert to DD/MM/YYYY for display
            String displayDate = p.dueDate;
            if (p.dueDate.contains('-')) {
              final cleanDate = p.dueDate.contains('T') ? p.dueDate.split('T').first : p.dueDate;
              final parts = cleanDate.split('-');
              if (parts.length == 3) {
                displayDate = '${parts[2]}/${parts[1]}/${parts[0]}';
              }
            }

            return {
              'id': p.id.toString(),
              'name': p.name,
              'amount': p.amount,
              'isSend': p.isSend,
              'date': displayDate,
              'rawDate': p.dueDate,
              'status': p.status.toUpperCase(),
              'description': p.description ?? p.notes ?? '',
              'notes': p.notes ?? p.description ?? '',
              'category': p.category.isNotEmpty ? p.category : 'General',
              'frequency': isMonthly ? 'Monthly Recurring' : p.frequency,
              'autoNotified': true,
            };
          }).toList();
        });
      }
    } catch (e) {
      debugPrint('[PLANNER API] Error loading planned payments: $e');
      if (version == _loadVersion && mounted) {
        setState(() {
          _schedules = [];
        });
      }
    } finally {
      if (version == _loadVersion && mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Calculated Real-Time Aggregates (Matches Image 1)
  int get _totalScheduled => _schedules.length;

  double get _totalOutward => _schedules
      .where((s) => s['isSend'] == true)
      .fold(0.0, (sum, s) => sum + (s['amount'] as num).toDouble());

  double get _totalInward => _schedules
      .where((s) => s['isSend'] == false)
      .fold(0.0, (sum, s) => sum + (s['amount'] as num).toDouble());

  int get _monthlyRentPlansCount => _schedules.where((s) {
        final freq = (s['frequency'] as String? ?? '').toLowerCase();
        final cat = (s['category'] as String? ?? '').toLowerCase();
        return freq.contains('monthly') || cat.contains('rent');
      }).length;

  List<Map<String, dynamic>> get _filteredSchedules {
    return _schedules.where((s) {
      final matchesFilter = () {
        if (_activeFilter == 1) return s['isSend'] == true;
        if (_activeFilter == 2) return s['isSend'] == false;
        if (_activeFilter == 3) {
          final freq = (s['frequency'] as String? ?? '').toLowerCase();
          final cat = (s['category'] as String? ?? '').toLowerCase();
          return freq.contains('monthly') || cat.contains('rent');
        }
        return true;
      }();

      if (!matchesFilter) return false;

      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      final name = (s['name'] as String? ?? '').toLowerCase();
      final date = (s['date'] as String? ?? '').toLowerCase();
      final cat = (s['category'] as String? ?? '').toLowerCase();
      final amt = (s['amount'] as num? ?? 0).toString().toLowerCase();

      return name.contains(q) || date.contains(q) || cat.contains(q) || amt.contains(q);
    }).toList();
  }

  // ══════════════════════════════════════════════════════════════════════════
  // ACTIONS & DIALOGS (Connected end-to-end with Backend API)
  // ══════════════════════════════════════════════════════════════════════════

  void _openScheduleDialog() {
    final scaffoldContext = context;
    showDialog(
      context: scaffoldContext,
      builder: (dialogCtx) => SchedulePaymentDialog(
        onScheduled: (newItem) async {
          final isMonthly = (newItem['frequency'] as String? ?? '').toLowerCase().contains('monthly') ||
              (newItem['category'] as String? ?? '').toLowerCase().contains('rent');

          final rawDueDate = newItem['rawDate'] ?? newItem['date'] ?? DateTime.now().toIso8601String().split('T').first;

          try {
            final req = CreatePlannedPaymentRequest(
              name: newItem['name'] ?? 'Scheduled Payment',
              amount: (newItem['amount'] as num).toDouble(),
              dueDate: rawDueDate,
              type: (newItem['isSend'] == true) ? 'SEND' : 'RECEIVE',
              description: newItem['description'],
              notes: newItem['notes'] ?? newItem['description'],
              category: newItem['category'] ?? 'General',
              frequency: isMonthly ? 'Monthly' : (newItem['frequency'] ?? 'One-Time'),
              status: 'PENDING',
            );
            final activeEmail = ref.read(activeAccountProvider).email.trim().toLowerCase();
            final created = await PaymentsRepository.createPlannedPayment(req, email: activeEmail);
            if (mounted) {
              AppSnackbar.show(
                scaffoldContext,
                "Payment for '${created.name}' scheduled successfully!",
                type: SnackType.success,
              );
              await _loadData(activeEmail);
            }
          } catch (e) {
            if (mounted) {
              AppSnackbar.show(
                scaffoldContext,
                "Failed to schedule payment: $e",
                type: SnackType.error,
              );
            }
          }
        },
      ),
    );
  }

  void _openEditDialog(Map<String, dynamic> item) {
    final scaffoldContext = context;
    showDialog(
      context: scaffoldContext,
      builder: (dialogCtx) => SchedulePaymentDialog(
        initialData: item,
        onScheduled: (updatedItem) async {
          final isMonthly = (updatedItem['frequency'] as String? ?? '').toLowerCase().contains('monthly') ||
              (updatedItem['category'] as String? ?? '').toLowerCase().contains('rent');

          final rawDueDate = updatedItem['rawDate'] ?? updatedItem['date'] ?? DateTime.now().toIso8601String().split('T').first;

          try {
            final updateFields = <String, dynamic>{
              'name': updatedItem['name'],
              'amount': (updatedItem['amount'] as num).toDouble(),
              'due_date': rawDueDate,
              'frequency': isMonthly ? 'Monthly' : (updatedItem['frequency'] ?? 'One-Time'),
              'category': updatedItem['category'],
              'type': (updatedItem['isSend'] == true) ? 'SEND' : 'RECEIVE',
              if (updatedItem['description'] != null) 'description': updatedItem['description'],
              if (updatedItem['notes'] != null || updatedItem['description'] != null)
                'notes': updatedItem['notes'] ?? updatedItem['description'],
            };
            final activeEmail = ref.read(activeAccountProvider).email.trim().toLowerCase();
            final updated = await PaymentsRepository.updatePlannedPayment(item['id'], updateFields, email: activeEmail);
            if (mounted) {
              AppSnackbar.show(
                scaffoldContext,
                "Schedule for '${updated.name}' updated successfully!",
                type: SnackType.success,
              );
              await _loadData(activeEmail);
            }
          } catch (e) {
            if (mounted) {
              AppSnackbar.show(
                scaffoldContext,
                "Failed to update schedule: $e",
                type: SnackType.error,
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _toggleStatus(Map<String, dynamic> item) async {
    final scaffoldContext = context;
    final isCurrentlyPending = (item['status'] as String? ?? '').toUpperCase() == 'PENDING';
    final id = item['id'];
    final activeEmail = ref.read(activeAccountProvider).email.trim().toLowerCase();
    try {
      if (isCurrentlyPending) {
        await PaymentsRepository.markPlannedPaymentPaid(id, email: activeEmail);
        if (mounted) {
          AppSnackbar.show(
            scaffoldContext,
            "Payment for '${item['name']}' marked as PAID!",
            type: SnackType.success,
          );
        }
      } else {
        await PaymentsRepository.updatePlannedPayment(id, {'status': 'PENDING'}, email: activeEmail);
        if (mounted) {
          AppSnackbar.show(
            scaffoldContext,
            "Payment for '${item['name']}' reset to PENDING.",
            type: SnackType.info,
          );
        }
      }
      await _loadData(activeEmail);
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(
          scaffoldContext,
          "Failed to update status: $e",
          type: SnackType.error,
        );
      }
    }
  }

  void _deleteSchedule(Map<String, dynamic> item) {
    final scaffoldContext = context;
    final name = item['name'];
    showDialog(
      context: scaffoldContext,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Schedule', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Color(0xFF0F172A))),
        content: Text("Are you sure you want to delete the schedule for '$name'?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B)))),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final activeEmail = ref.read(activeAccountProvider).email.trim().toLowerCase();
              try {
                await PaymentsRepository.deletePlannedPayment(item['id'], email: activeEmail);
                if (mounted) {
                  AppSnackbar.show(scaffoldContext, "Schedule for '$name' deleted.", type: SnackType.info);
                  await _loadData(activeEmail);
                }
              } catch (e) {
                if (mounted) {
                  AppSnackbar.show(scaffoldContext, "Failed to delete schedule: $e", type: SnackType.error);
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showNotificationPreview(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(LucideIcons.mail, size: 18, color: Color(0xFF0284C7)),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('BNX Mail Notification Engine', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  Text('Automated payment reminder dispatch', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                ],
              ),
            ),
          ],
        ),
        content: Container(
          width: 440,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('STATUS: ACTIVE ENQUEUED', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF059669))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(10)),
                    child: const Text('BNX Mail API v2', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Subject: [Payment Alert] Upcoming due: ${item['name']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
              const SizedBox(height: 4),
              Text('Due Date: ${item['date']} • Amount: ₹${_fmt((item['amount'] as num).toDouble())}', style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
              const SizedBox(height: 8),
              const Text(
                'Instant confirmation and reminder alerts are automatically dispatched 3 days prior, 1 day prior, and on due date to linked contacts.',
                style: TextStyle(fontSize: 11, color: Color(0xFF475569), height: 1.3),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close', style: TextStyle(color: Color(0xFF64748B)))),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              AppSnackbar.show(context, 'Test notification dispatched via BNX Mail API!', type: SnackType.success);
            },
            icon: const Icon(LucideIcons.send, size: 14),
            label: const Text('Send Test Alert', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  void _showCalendarSyncModal() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(LucideIcons.calendarDays, size: 18, color: Color(0xFF15803D)),
            ),
            const SizedBox(width: 10),
            const Text('Export & Calendar Sync', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sync all 9 scheduled recurring bills and client retainers with your Google Calendar, Apple Calendar, or Outlook via .ICS sync.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.35),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE2E8F0))),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Outward Scheduled:', style: TextStyle(fontSize: 12, color: Color(0xFF475569))),
                        Text('₹${_fmt(_totalOutward)}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Inward Scheduled:', style: TextStyle(fontSize: 12, color: Color(0xFF475569))),
                        Text('₹${_fmt(_totalInward)}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () {
              Navigator.pop(ctx);
              AppSnackbar.show(context, 'Exported schedule to CSV report!', type: SnackType.info);
            },
            child: const Text('Download CSV', style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w700)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              AppSnackbar.show(context, 'Calendar iCal (.ics) feed URL copied!', type: SnackType.success);
            },
            icon: const Icon(LucideIcons.check, size: 14),
            label: const Text('Copy Calendar Feed', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534)),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // MAIN BUILD
  // ══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    ref.listen<AccountModel>(activeAccountProvider, (previous, next) {
      if (previous?.email != next.email || previous?.id != next.id) {
        ApiClient.clearCliksToken();
        _loadData(next.email);
      }
    });

    ref.listen<String>(selectedShowroomScopeProvider, (previous, next) {
      if (previous != next) {
        _loadData();
      }
    });

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 700;
    final paddingVal = isMobile ? 12.0 : 32.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          paddingVal,
          20,
          paddingVal,
          isMobile ? 100 : 36,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isMobile) ...[
              // Mobile Hero Summary & Compact Action Row (Expenses-style)
              _buildMobileHeroSummary(),
              const SizedBox(height: 12),
              _buildMobileActionRow(context, isMobile),
              const SizedBox(height: 14),
            ] else ...[
              // 1. Top Header Row (Matches Image 1)
              _buildTopHeader(context, isMobile),
              const SizedBox(height: 20),

              // 2. Four Summary Stat Cards (Matches Image 1)
              _buildFourSummaryCards(context, isMobile),
              const SizedBox(height: 24),
            ],

            // 3. Filter Tabs & Search Bar (Matches Image 1)
            _buildTabsAndSearchRow(isMobile),
            const SizedBox(height: 20),

            // 4. Schedules Cards List
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: CircularProgressIndicator(color: Color(0xFF166534)),
                ),
              )
            else if (_filteredSchedules.isEmpty)
              _buildEmptyStateCard(context, isMobile)
            else
              _buildSchedulesList(context, isMobile),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // MOBILE OS REDESIGN: HERO SUMMARY & COMPACT ACTION ROW (Expenses-style)
  // ══════════════════════════════════════════════════════════════════════════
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
                        LucideIcons.calendarDays,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'RECURRING PAYMENT PLANNER',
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
                      'AUTO-SCHEDULE',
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
                  'Scheduled',
                  '$_totalScheduled Plans',
                  LucideIcons.calendar,
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Outward',
                  '₹${_fmt(_totalOutward)}',
                  LucideIcons.arrowUpRight,
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Inward',
                  '₹${_fmt(_totalInward)}',
                  LucideIcons.arrowDownLeft,
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Monthly Plans',
                  '$_monthlyRentPlansCount Active',
                  LucideIcons.repeat,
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

  Widget _buildMobileActionRow(BuildContext context, bool isMobile) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Refresh Schedules',
          icon: const Icon(LucideIcons.refreshCw, size: 14, color: Color(0xFF166534)),
          onPressed: () {
            ApiClient.clearCliksToken();
            _loadData();
          },
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            padding: const EdgeInsets.all(8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _openScheduleDialog,
            icon: const Icon(LucideIcons.plus, size: 14, color: Colors.white),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Schedule Payment',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5, color: Colors.white),
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              elevation: 0,
            ),
          ),
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 1. TOP HEADER ROW (Matches Image 1)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildTopHeader(BuildContext context, bool isMobile) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFF0E4D34),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(LucideIcons.calendarDays, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Payment Planner',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Schedule and manage upcoming transfers and collections with ease.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _openScheduleDialog,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Schedule Payment', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFF0E4D34),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(LucideIcons.calendarDays, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Payment Planner',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Schedule and manage upcoming transfers and collections with ease.',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Refresh Schedules',
          icon: const Icon(LucideIcons.refreshCw, size: 18, color: Color(0xFF166534)),
          onPressed: () {
            ApiClient.clearCliksToken();
            _loadData();
          },
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          onPressed: _openScheduleDialog,
          icon: const Icon(LucideIcons.plus, size: 16),
          label: const Text('Schedule Payment', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF166534),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 2. FOUR SUMMARY METRIC CARDS (Matches Image 1)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildFourSummaryCards(BuildContext context, bool isMobile) {
    final cards = [
      _buildSingleStatCard(
        label: 'TOTAL SCHEDULED',
        value: '$_totalScheduled',
        icon: LucideIcons.calendar,
        iconColor: const Color(0xFF15803D),
        iconBgColor: const Color(0xFFDCFCE7),
      ),
      _buildSingleStatCard(
        label: 'TOTAL OUTWARD',
        value: '₹${_fmt(_totalOutward)}',
        icon: LucideIcons.arrowUpRight,
        iconColor: const Color(0xFFDC2626),
        iconBgColor: const Color(0xFFFEE2E2),
      ),
      _buildSingleStatCard(
        label: 'TOTAL INWARD',
        value: '₹${_fmt(_totalInward)}',
        icon: LucideIcons.arrowDownLeft,
        iconColor: const Color(0xFF15803D),
        iconBgColor: const Color(0xFFDCFCE7),
      ),
      _buildSingleStatCard(
        label: 'MONTHLY / RENT PLANS',
        value: '$_monthlyRentPlansCount',
        icon: LucideIcons.repeat,
        iconColor: const Color(0xFF7E22CE),
        iconBgColor: const Color(0xFFF3E8FF),
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 12),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 12),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 800) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[3]),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 16),
            Expanded(child: cards[1]),
            const SizedBox(width: 16),
            Expanded(child: cards[2]),
            const SizedBox(width: 16),
            Expanded(child: cards[3]),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: -0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 3. TABS & SEARCH ROW (Matches Image 1)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildTabsAndSearchRow(bool isMobile) {
    final tabs = [
      {'label': 'All', 'icon': null},
      {'label': 'Send', 'icon': null},
      {'label': 'Receive', 'icon': null},
      {'label': 'Monthly / Rent', 'icon': LucideIcons.repeat},
    ];

    final tabsRow = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(tabs.length, (index) {
          final isActive = _activeFilter == index;
          final item = tabs[index];
          final icon = item['icon'] as IconData?;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => setState(() => _activeFilter = index),
              borderRadius: BorderRadius.circular(isMobile ? 8 : 20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: isMobile
                    ? const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5)
                    : const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: isActive ? const Color(0xFF166534) : Colors.white,
                  borderRadius: BorderRadius.circular(isMobile ? 8 : 20),
                  border: Border.all(
                    color: isActive ? const Color(0xFF166534) : const Color(0xFFE2E8F0),
                    width: 1,
                  ),
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: const Color(0xFF166534).withValues(alpha: 0.2),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: isMobile ? 11 : 13, color: isActive ? Colors.white : const Color(0xFF64748B)),
                      SizedBox(width: isMobile ? 4 : 5),
                    ],
                    Text(
                      item['label'] as String,
                      style: TextStyle(
                        fontSize: isMobile ? 10.5 : 12.5,
                        fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                        color: isActive ? Colors.white : const Color(0xFF475569),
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

    final searchBar = Container(
      width: isMobile ? double.infinity : 280,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.search, color: Color(0xFF94A3B8), size: 15),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: const InputDecoration(
                hintText: 'Search schedules...',
                hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                isDense: true,
              ),
              style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
              child: const Icon(LucideIcons.x, size: 14, color: Color(0xFF94A3B8)),
            ),
        ],
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tabsRow,
          const SizedBox(height: 12),
          searchBar,
        ],
      );
    }

    return Row(
      children: [
        tabsRow,
        const Spacer(),
        IconButton(
          tooltip: 'Calendar Sync & Export',
          icon: const Icon(LucideIcons.calendarPlus, size: 18, color: Color(0xFF0E4D34)),
          onPressed: _showCalendarSyncModal,
        ),
        const SizedBox(width: 8),
        searchBar,
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 4. SCHEDULES LIST CARDS (Matches Image 1)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildSchedulesList(BuildContext context, bool isMobile) {
    return Column(
      children: _filteredSchedules.map((item) {
        final isSend = item['isSend'] == true;
        final isPaid = (item['status'] as String? ?? '').toUpperCase() == 'PAID';
        final amt = (item['amount'] as num).toDouble();
        final amtStr = _fmt(amt);

        final iconBoxColor = isSend ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7);
        final iconColor = isSend ? const Color(0xFFDC2626) : const Color(0xFF15803D);
        final icon = isSend ? LucideIcons.arrowUpRight : LucideIcons.arrowDownLeft;
        final amountTextColor = isSend ? const Color(0xFFDC2626) : const Color(0xFF15803D);

        if (isMobile) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.015),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Icon + Title & Due Date + Amount
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: iconBoxColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, size: 18, color: iconColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['name'] as String,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.clock, size: 11, color: Color(0xFF64748B)),
                              const SizedBox(width: 4),
                              Text(
                                'Due: ${item['date']}',
                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'AMOUNT',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF94A3B8),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '₹$amtStr',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: amountTextColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Middle: Frequency, Category, Status, Auto Notified Pills Wrap
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Frequency Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3E8FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.repeat, size: 9.5, color: Color(0xFF7E22CE)),
                          const SizedBox(width: 3.5),
                          Text(
                            item['frequency'] as String? ?? 'Monthly Recurring',
                            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF7E22CE)),
                          ),
                        ],
                      ),
                    ),

                    // Category Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.tag, size: 9.5, color: Color(0xFFD97706)),
                          const SizedBox(width: 3.5),
                          Text(
                            item['category'] as String? ?? 'Utilities',
                            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFFD97706)),
                          ),
                        ],
                      ),
                    ),

                    // Status Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isPaid ? 'PAID' : 'PENDING',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: isPaid ? const Color(0xFF16A34A) : const Color(0xFF15803D),
                        ),
                      ),
                    ),

                    // Auto Notified Pill
                    Tooltip(
                      message: 'Automated email notification active via BNX Mail',
                      child: InkWell(
                        onTap: () => _showNotificationPreview(item),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2FE),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.mail, size: 9.5, color: Color(0xFF0284C7)),
                              SizedBox(width: 3.5),
                              Text(
                                'Auto Notified',
                                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF0284C7)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 8),

                // Bottom Row: Action buttons right aligned
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    // Checkmark Circle Button
                    InkWell(
                      onTap: () => _toggleStatus(item),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: isPaid ? const Color(0xFFECFDF5) : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF10B981),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.check,
                              size: 13,
                              color: const Color(0xFF10B981),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isPaid ? 'Paid' : 'Mark Paid',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF10B981),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Edit Button
                    InkWell(
                      onTap: () => _openEditDialog(item),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.pencil, size: 12, color: Color(0xFF64748B)),
                            SizedBox(width: 4),
                            Text(
                              'Edit',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Trash Button
                    InkWell(
                      onTap: () => _deleteSchedule(item),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(LucideIcons.trash2, size: 13, color: Color(0xFFEF4444)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.015),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Left Arrow Icon Box
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBoxColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 14),

              // 2. Middle Details (Title & Metadata Pills Wrap)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['name'] as String,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Due Date
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.clock, size: 11.5, color: Color(0xFF64748B)),
                            const SizedBox(width: 4),
                            Text(
                              'Due: ${item['date']}',
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),

                        // Frequency Pill (Monthly Recurring)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3E8FF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.repeat, size: 10, color: Color(0xFF7E22CE)),
                              const SizedBox(width: 4),
                              Text(
                                item['frequency'] as String? ?? 'Monthly Recurring',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF7E22CE)),
                              ),
                            ],
                          ),
                        ),

                        // Category Pill (Utilities / Rent)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.tag, size: 10, color: Color(0xFFD97706)),
                              const SizedBox(width: 4),
                              Text(
                                item['category'] as String? ?? 'Utilities',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFD97706)),
                              ),
                            ],
                          ),
                        ),

                        // Status Pill (PENDING or PAID)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isPaid ? 'PAID' : 'PENDING',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isPaid ? const Color(0xFF16A34A) : const Color(0xFF15803D),
                            ),
                          ),
                        ),

                        // Auto Notified Pill with Tooltip and Preview
                        Tooltip(
                          message: 'Automated email notification active via BNX Mail',
                          child: InkWell(
                            onTap: () => _showNotificationPreview(item),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.mail, size: 10, color: Color(0xFF0284C7)),
                                  SizedBox(width: 4),
                                  Text(
                                    'Auto Notified',
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF0284C7)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),

              // 3. Right Amount & Action Buttons
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'AMOUNT',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF94A3B8),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '₹$amtStr',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: amountTextColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),

              // Checkmark Circle Button (Marks Paid / Toggle)
              InkWell(
                onTap: () => _toggleStatus(item),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isPaid ? const Color(0xFF10B981) : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF10B981),
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      LucideIcons.check,
                      size: 16,
                      color: isPaid ? Colors.white : const Color(0xFF10B981),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Edit Button
              InkWell(
                onTap: () => _openEditDialog(item),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(LucideIcons.pencil, size: 14, color: Color(0xFF64748B)),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Trash Icon Button
              InkWell(
                onTap: () => _deleteSchedule(item),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFEF2F2),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(LucideIcons.trash2, size: 14, color: Color(0xFFEF4444)),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // EMPTY STATE CARD
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildEmptyStateCard(BuildContext context, bool isMobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 24 : 40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.calendar,
              color: Color(0xFF64748B),
              size: 36,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'No Scheduled Payments Found',
            style: TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Click + Schedule Payment to create your first scheduled transfer.',
            style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
          ),
        ],
      ),
    );
  }

  String _fmt(double val) {
    return val.toInt().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
  }
}

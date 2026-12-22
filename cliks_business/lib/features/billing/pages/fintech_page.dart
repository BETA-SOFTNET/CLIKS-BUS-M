import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../widgets/app_ui_kit.dart';
import '../audit_center/models/ca_models.dart';
import '../audit_center/providers/ca_state_provider.dart';

class FintechPage extends ConsumerStatefulWidget {
  const FintechPage({super.key});

  @override
  ConsumerState<FintechPage> createState() => _FintechPageState();
}

class _FintechPageState extends ConsumerState<FintechPage> {
  // ─── CONNECTION / INVITE STATE ───
  final TextEditingController _inviteEmailCtrl = TextEditingController();

  // ─── CREDENTIALS STATE ───
  String _selectedPortal = 'GST Portal';
  bool _showPassword = false;
  DateTime? _syncedCredsTimestamp;

  static const Map<String, String> _portalApiKeys = {
    'GST Portal': 'gst',
    'Income Tax': 'incometax',
    'TRACES': 'traces',
    'MCA Portal': 'mca',
    'EPFO / ESIC': 'epfo',
  };

  void _syncPortalControllers(CaResourceState<CaOwnerCredentialsModel> credsState) {
    if (!credsState.isLoaded || credsState.lastFetchedAt == _syncedCredsTimestamp) {
      return;
    }
    _syncedCredsTimestamp = credsState.lastFetchedAt;
    for (final entry in _portalApiKeys.entries) {
      final cred = credsState.data.forPortalKey(entry.value);
      _usernameControllers[entry.key]?.text = cred.username;
      _passwordControllers[entry.key]?.text = cred.password;
    }
  }

  Future<void> _handleSavePortalCredentials() async {
    final portalKey = _portalApiKeys[_selectedPortal] ?? 'gst';
    final username = (_usernameControllers[_selectedPortal]?.text ?? '').trim();
    final password = (_passwordControllers[_selectedPortal]?.text ?? '').trim();
    if (username.isEmpty || password.isEmpty) {
      AppSnackbar.show(
        context,
        'Please enter both $_selectedPortal username and password.',
        type: SnackType.error,
      );
      return;
    }
    try {
      await ref.read(caStateProvider.notifier).saveOwnerCredentials({
        'portal': portalKey,
        'username': username,
        'password': password,
        'isShared': true,
        'sharedStatus': 'Shared',
        if (portalKey == 'gst') ...{
          'gstUsername': username,
          'gstPassword': password,
          'gstShareStatus': 'Shared',
        },
      });
      if (!mounted) return;
      AppSnackbar.show(
        context,
        '$_selectedPortal credentials saved and shared with CA.',
        type: SnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.toString(), type: SnackType.error);
    }
  }

  final Map<String, TextEditingController> _usernameControllers = {
    'GST Portal': TextEditingController(),
    'Income Tax': TextEditingController(),
    'TRACES': TextEditingController(),
    'MCA Portal': TextEditingController(),
    'EPFO / ESIC': TextEditingController(),
  };

  final Map<String, TextEditingController> _passwordControllers = {
    'GST Portal': TextEditingController(),
    'Income Tax': TextEditingController(),
    'TRACES': TextEditingController(),
    'MCA Portal': TextEditingController(),
    'EPFO / ESIC': TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(caStateProvider.notifier).initializeIfNeeded();
    });
  }

  @override
  void dispose() {
    _inviteEmailCtrl.dispose();
    for (final controller in _usernameControllers.values) {
      controller.dispose();
    }
    for (final controller in _passwordControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _buildCaInlineState({
    required bool isLoading,
    required String? error,
    required bool hasData,
    required VoidCallback onRetry,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    if (isLoading && !hasData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              SizedBox(height: 10),
              Text(
                'Loading Audit Center data...',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      );
    }

    if (error != null && !hasData) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.alertCircle, size: 26, color: Color(0xFFDC2626)),
              const SizedBox(height: 8),
              Text(
                error,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(LucideIcons.refreshCw, size: 13),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.inbox, size: 26, color: Color(0xFF94A3B8)),
            const SizedBox(height: 8),
            Text(
              emptyTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
            ),
            if (emptySubtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                emptySubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(caStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 980;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 20,
            vertical: isMobile ? 12 : 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),
              child: isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildComplianceChecklistCard(),
                        _buildProfessionalInvoicesSection(),
                        const SizedBox(height: 20),
                        _buildAccountantConnectionCard(),
                        const SizedBox(height: 20),
                        _buildPortalCredentialsCard(),
                        const SizedBox(height: 20),
                        _buildPaymentHistoryCard(),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left Column (Compliance Checklist, CA Invoices & Credentials)
                        Expanded(
                          flex: 11,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildComplianceChecklistCard(),
                              _buildProfessionalInvoicesSection(),
                              const SizedBox(height: 20),
                              _buildPortalCredentialsCard(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        // Right Column (Accountant Connection & Payment History)
                        Expanded(
                          flex: 9,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildAccountantConnectionCard(),
                              const SizedBox(height: 20),
                              _buildPaymentHistoryCard(),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // CARD 1: FIN-PRO-Assigned Compliance Checklist
  // ═══════════════════════════════════════════════════════════════
  Widget _buildComplianceChecklistCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          const Row(
            children: [
              Icon(
                LucideIcons.circleCheck,
                color: Color(0xFF2563EB),
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '📋 FIN-PRO-Assigned Compliance Checklist',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            "These are the live compliance and audit actions assigned to your account by your connected FIN-PRO. Mark them as 'Completed' or 'In Progress' to sync status in real time.",
            style: TextStyle(
              fontSize: 12,
              color: Color(0xFF64748B),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),

          // Checklist Table backed by GET /ca/tasks
          Builder(
            builder: (context) {
              final tasksAsync = ref.read(caStateProvider).tasks;
              final tasks = tasksAsync.data;
              if ((tasksAsync.isLoading || tasksAsync.error != null) &&
                  tasks.isEmpty) {
                return _buildCaInlineState(
                  isLoading: tasksAsync.isLoading,
                  error: tasksAsync.error,
                  hasData: false,
                  onRetry: () => ref.read(caStateProvider.notifier).fetchTasks(force: true),
                  emptyTitle: 'No Active Tasks',
                  emptySubtitle:
                      "Your FIN-PRO Advisor hasn't assigned any compliance checklists to your email yet.",
                );
              }
              if (tasks.isEmpty) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          LucideIcons.circleCheck,
                          size: 20,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No Active Tasks',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        "Your FIN-PRO Advisor hasn't assigned any compliance checklists to your email yet.",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                );
              }
              return LayoutBuilder(
                builder: (context, constraints) {
                  final double minWidth = 640;
                  final double actualWidth =
                      constraints.maxWidth < minWidth ? minWidth : constraints.maxWidth;

                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: actualWidth,
                      child: Table(
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        columnWidths: const {
                          0: FlexColumnWidth(1.8),
                          1: FlexColumnWidth(1.5),
                          2: FlexColumnWidth(1.1),
                          3: FlexColumnWidth(3.2),
                        },
                        children: [
                          TableRow(
                            decoration: const BoxDecoration(
                              color: Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(8),
                                topRight: Radius.circular(8),
                              ),
                            ),
                            children: [
                              _buildSortableTableHeader('TASK DETAILS'),
                              _buildSortableTableHeader('DUE DATE'),
                              _buildSortableTableHeader('PRIORITY'),
                              _buildSortableTableHeader('FILING STATUS / ACTION'),
                            ],
                          ),
                          ...List.generate(tasks.length, (index) {
                            final task = tasks[index];
                            final isCompleted =
                                task.status.toLowerCase() == 'completed';

                            return TableRow(
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: index == tasks.length - 1
                                        ? Colors.transparent
                                        : const Color(0xFFF1F5F9),
                                  ),
                                ),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        task.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      if (task.description.isNotEmpty)
                                        Text(
                                          task.description,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                        ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text('📅', style: TextStyle(fontSize: 12)),
                                        const SizedBox(width: 5),
                                        Text(
                                          task.dueDate.isNotEmpty ? task.dueDate : '—',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF334155),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        task.priority,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF2563EB),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            AppSnackbar.show(
                                              context,
                                              'Task status update endpoint is not available in the current backend API.',
                                              type: SnackType.info,
                                            );
                                          },
                                          borderRadius: BorderRadius.circular(8),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: isCompleted
                                                  ? const Color(0xFFECFDF5)
                                                  : const Color(0xFFEFF6FF),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isCompleted
                                                    ? const Color(0xFFA7F3D0)
                                                    : const Color(0xFFBFDBFE),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  isCompleted ? LucideIcons.check : LucideIcons.zap,
                                                  size: 12,
                                                  color: isCompleted
                                                      ? const Color(0xFF059669)
                                                      : const Color(0xFF2563EB),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  task.status,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: isCompleted
                                                        ? const Color(0xFF059669)
                                                        : const Color(0xFF2563EB),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          task.uploadStatus,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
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
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSortableTableHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(LucideIcons.filter, size: 10, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // CARD 2: Accountant Connection
  // ═══════════════════════════════════════════════════════════════
  Widget _buildAccountantConnectionCard() {
    final caState = ref.read(caStateProvider);
    final partners = caState.connectedPartners;
    final partner = partners.isNotEmpty ? partners.first : null;
    final isConnected = partner != null;
    final pendingOutgoing = caState.outgoingInvitations.data
        .where((inv) {
          final st = inv.status.toUpperCase();
          return st == 'PENDING' || st == 'INVITED' || st == 'SENT';
        })
        .toList();
    final hasPendingAcceptance = !isConnected && pendingOutgoing.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              const Icon(LucideIcons.users, color: Color(0xFF2563EB), size: 18),
              const SizedBox(width: 8),
              const Text('🤝', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Accountant\nConnection',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    height: 1.2,
                  ),
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isConnected
                            ? const Color(0xFFECFDF5)
                            : hasPendingAcceptance
                                ? const Color(0xFFFEF3C7)
                                : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isConnected
                              ? const Color(0xFFBBF7D0)
                              : hasPendingAcceptance
                                  ? const Color(0xFFFDE68A)
                                  : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isConnected
                                ? LucideIcons.check
                                : hasPendingAcceptance
                                    ? LucideIcons.clock
                                    : LucideIcons.userX,
                            size: 12,
                            color: isConnected
                                ? const Color(0xFF16A34A)
                                : hasPendingAcceptance
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFF64748B),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isConnected
                                ? 'Connected'
                                : hasPendingAcceptance
                                    ? 'Pending Acceptance'
                                    : 'Not Connected',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isConnected
                                  ? const Color(0xFF16A34A)
                                  : hasPendingAcceptance
                                      ? const Color(0xFFB45309)
                                      : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        if (isConnected) {
                          _showChatDialog(partner);
                        } else {
                          AppSnackbar.show(
                            context,
                            'Connect a FIN-PRO partner to start a live chat.',
                            type: SnackType.info,
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.messageSquare, size: 14, color: Color(0xFF475569)),
                            if (isConnected && caState.unreadChatCount > 0) ...[
                              const SizedBox(width: 4),
                              Text(
                                '${caState.unreadChatCount}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                        final count = caState.auditSessions.data.length;
                        if (!isConnected) {
                          AppSnackbar.show(
                            context,
                            'No FIN-PRO partner connected yet ($count audit sessions).',
                            type: SnackType.info,
                          );
                          return;
                        }
                        AppSnackbar.show(
                          context,
                          count > 0
                              ? '$count active audit session(s) synced for ${partner.email}.'
                              : 'No active audit sessions recorded for ${partner.email}.',
                          type: SnackType.info,
                        );
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                      child: const Icon(LucideIcons.timer, size: 14, color: Color(0xFF475569)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),

          if (caState.clients.isLoading && !caState.clients.isLoaded)
            _buildCaInlineState(
              isLoading: true,
              error: null,
              hasData: false,
              onRetry: () => ref.read(caStateProvider.notifier).fetchClients(force: true),
              emptyTitle: 'Not Connected',
              emptySubtitle: '',
            )
          else if (isConnected)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: partners.map((p) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFDCFCE7)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: Color(0xFFDCFCE7),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(LucideIcons.user, color: Color(0xFF16A34A), size: 18),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.email.isNotEmpty ? p.email : p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF166534),
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    p.connectedAt.isNotEmpty
                                        ? 'Authorized Accountant Partner •\nConnected since ${p.connectedAt}'
                                        : 'Authorized Accountant Partner • ${p.role}',
                                    style: const TextStyle(
                                      color: Color(0xFF16A34A),
                                      fontSize: 10.5,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _handleRevokePartner(p),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF1F2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFFECDD3)),
                                ),
                                child: const Text(
                                  'Revoke Access',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFE11D48),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Security Clearance & Shared Privileges:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildStaticPrivilegesGrid(),
                    ],
                  ),
                );
              }).toList(),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Invite your FIN-PRO Advisory Partner to securely manage your taxes, scan transactions for compliance, and compile operational financial audits in real time.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.4),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inviteEmailCtrl,
                        style: const TextStyle(fontSize: 12.5),
                        decoration: _inputDecoration().copyWith(
                          hintText: "Enter your FIN-PRO's professional email...",
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: caState.isSubmitting ? null : _handleInviteAccountant,
                      icon: const Icon(LucideIcons.plus, size: 14),
                      label: Text(
                        caState.isSubmitting ? 'Sending...' : 'Invite FIN-PRO',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
                if (hasPendingAcceptance) ...[
                  const SizedBox(height: 12),
                  ...pendingOutgoing.map(
                    (inv) => Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.clock,
                            size: 14,
                            color: Color(0xFFB45309),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Invitation sent to ${inv.email.isNotEmpty ? inv.email : inv.name} — awaiting acceptance',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                const Text(
                  'What you will share with your FIN-PRO:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 10),
                _buildStaticPrivilegesGrid(),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildStaticPrivilegesGrid() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildPrivilegeTile(
                title: 'Check GST & Tax Records',
                subtitle: 'Validates input credit & filing status',
                granted: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPrivilegeTile(
                title: 'Analyze Invoices & Fraud Risks',
                subtitle: 'Flags suspicious payments & variance scores',
                granted: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildPrivilegeTile(
                title: 'Map International Accounts',
                subtitle: 'IFRS / US GAAP layout mapping',
                granted: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPrivilegeTile(
                title: 'Reconcile Bank Feed Transactions',
                subtitle: 'Matches inbound ledger payments',
                granted: true,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProfessionalInvoicesSection() {
    final caState = ref.read(caStateProvider);
    final invoicesAsync = caState.invoices;
    if (invoicesAsync.isLoading && invoicesAsync.data.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          padding: const EdgeInsets.all(20),
          child: _buildCaInlineState(
            isLoading: true,
            error: null,
            hasData: false,
            onRetry: () => ref.read(caStateProvider.notifier).fetchInvoices(force: true),
            emptyTitle: 'No professional service invoices yet.',
            emptySubtitle: '',
          ),
        ),
      );
    }
    if (invoicesAsync.error != null && invoicesAsync.data.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          padding: const EdgeInsets.all(20),
          child: _buildCaInlineState(
            isLoading: false,
            error: invoicesAsync.error,
            hasData: false,
            onRetry: () => ref.read(caStateProvider.notifier).fetchInvoices(force: true),
            emptyTitle: 'No professional service invoices yet.',
            emptySubtitle: '',
          ),
        ),
      );
    }
    if (invoicesAsync.data.isEmpty) {
      return const SizedBox.shrink();
    }
    final primaryInvoice =
        invoicesAsync.data.where((i) => i.status != 'PAID').firstOrNull ??
            invoicesAsync.data.first;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: _buildProfessionalInvoiceCard(primaryInvoice),
    );
  }

  Widget _buildProfessionalInvoiceCard(CaInvoiceModel inv) {
    final isPaid = inv.status == 'PAID';
    final caLabel = inv.caName.isNotEmpty
        ? inv.caName
        : (inv.caEmail.isNotEmpty ? inv.caEmail : '—');
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPaid ? const Color(0xFFE2E8F0) : const Color(0xFF1D4ED8),
          width: isPaid ? 1 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.briefcase, size: 17, color: Color(0xFF1E3A8A)),
              const SizedBox(width: 8),
              const Text('💼', style: TextStyle(fontSize: 15)),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'CA Professional Service Invoice',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  isPaid ? 'Paid' : 'Payment Pending',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isPaid ? const Color(0xFF166534) : const Color(0xFFDC2626),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 420;
              final itemWidth = narrow
                  ? (constraints.maxWidth - 12) / 2
                  : (constraints.maxWidth - 24) / 3;
              Widget metaItem(String label, String value, {Color valueColor = const Color(0xFF0F172A)}) {
                return SizedBox(
                  width: itemWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: valueColor,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return Wrap(
                spacing: 12,
                runSpacing: 14,
                children: [
                  metaItem('ACCOUNTANT / CA', caLabel),
                  metaItem('INVOICE NUMBER', inv.invoiceNumber),
                  metaItem('AUDIT DATE', inv.invoiceDate.isNotEmpty ? inv.invoiceDate : '—'),
                  metaItem('TOTAL DURATION', inv.title.isNotEmpty ? inv.title : '—', valueColor: const Color(0xFF2563EB)),
                  metaItem('PROFESSIONAL FEE', '₹${inv.professionalFee.toStringAsFixed(0)}'),
                  metaItem('GRAND TOTAL (INCL GST)', '₹${inv.grandTotal.toStringAsFixed(0)}', valueColor: const Color(0xFF16A34A)),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 400;
              final viewBtn = OutlinedButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(inv.invoiceNumber),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Title: ${inv.title}'),
                          Text('Accountant: $caLabel'),
                          Text('Date: ${inv.invoiceDate.isNotEmpty ? inv.invoiceDate : '—'}'),
                          Text('Professional Fee: ₹${inv.professionalFee.toStringAsFixed(2)}'),
                          Text('GST: ₹${inv.gstAmount.toStringAsFixed(2)}'),
                          Text('Grand Total: ₹${inv.grandTotal.toStringAsFixed(2)}'),
                          Text('Status: ${inv.status}'),
                        ],
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                      ],
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xFFF1F5F9),
                  foregroundColor: const Color(0xFF334155),
                  side: BorderSide.none,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('View Invoice', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              );
              final downloadBtn = OutlinedButton(
                onPressed: () {
                  AppSnackbar.show(
                    context,
                    'Invoice ${inv.invoiceNumber} summary ready.',
                    type: SnackType.info,
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1D4ED8),
                  side: const BorderSide(color: Color(0xFF1D4ED8)),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Download PDF', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              );
              final payBtn = !isPaid
                  ? ElevatedButton(
                      onPressed: () => _openPayCaInvoiceDialog(inv),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF15803D),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Pay Now', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    )
                  : null;

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: viewBtn),
                        const SizedBox(width: 8),
                        Expanded(child: downloadBtn),
                      ],
                    ),
                    if (payBtn != null) ...[
                      const SizedBox(height: 8),
                      payBtn,
                    ],
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: viewBtn),
                  const SizedBox(width: 10),
                  Expanded(child: downloadBtn),
                  if (payBtn != null) ...[
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: payBtn),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _handleInviteAccountant() async {
    final email = _inviteEmailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      AppSnackbar.show(context, 'Enter a valid email address.', type: SnackType.error);
      return;
    }
    if (!email.toLowerCase().endsWith('@bnxmail.com')) {
      AppSnackbar.show(
        context,
        'Only @bnxmail.com addresses can be connected as a FIN-PRO partner.',
        type: SnackType.error,
      );
      return;
    }
    try {
      await ref.read(caStateProvider.notifier).inviteTeamMember(email: email);
      if (!mounted) return;
      _inviteEmailCtrl.clear();
      AppSnackbar.show(context, 'Invitation sent to $email.', type: SnackType.success);
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.toString(), type: SnackType.error);
    }
  }

  Future<void> _handleRevokePartner(
    ({String id, String email, String name, String connectedAt, String role, bool isTeamMember}) partner,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revoke Access'),
        content: Text('Remove ${partner.email.isNotEmpty ? partner.email : partner.name} from this account?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(caStateProvider.notifier).removeTeamMember(partner.id);
      if (!mounted) return;
      AppSnackbar.show(context, 'Access revoked.', type: SnackType.success);
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.toString(), type: SnackType.error);
    }
  }

  Future<void> _openPayCaInvoiceDialog(CaInvoiceModel inv) async {
    String selectedMethod = 'UPI';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text('Pay ${inv.invoiceNumber}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Grand Total: ₹${inv.grandTotal.toStringAsFixed(2)}'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedMethod,
                decoration: const InputDecoration(
                  labelText: 'Payment Method',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const ['UPI', 'Net Banking', 'Card']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => selectedMethod = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
              child: const Text('Confirm Payment'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(caStateProvider.notifier).payInvoice(
            invoiceId: inv.id,
            paymentMethod: selectedMethod,
          );
      if (!mounted) return;
      AppSnackbar.show(context, 'Payment confirmed for ${inv.invoiceNumber}.', type: SnackType.success);
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.toString(), type: SnackType.error);
    }
  }

  Widget _buildPrivilegeTile({
    required String title,
    required String subtitle,
    bool granted = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                granted ? LucideIcons.check : LucideIcons.lock,
                size: 14,
                color: granted ? const Color(0xFF16A34A) : const Color(0xFF64748B),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 20),
            child: Text(
              subtitle,
              style: const TextStyle(
                fontSize: 10,
                color: Color(0xFF64748B),
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // CARD 3: Government & Compliance Portal Credentials
  // ═══════════════════════════════════════════════════════════════
  Widget _buildPortalCredentialsCard() {
    final portals = ['GST Portal', 'Income Tax', 'TRACES', 'MCA Portal', 'EPFO / ESIC'];
    final caState = ref.read(caStateProvider);
    _syncPortalControllers(caState.ownerCredentials);
    final currentPortalKey = _portalApiKeys[_selectedPortal] ?? 'gst';
    final currentCred = caState.ownerCredentials.data.forPortalKey(currentPortalKey);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          const Row(
            children: [
              Text('🔐', style: TextStyle(fontSize: 16)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Government & Compliance Portal Credentials (Private Sharing)',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Only your connected Chartered Accountant / Auditor can access these credentials after you choose to share them.',
            style: TextStyle(
              fontSize: 12,
              color: Color(0xFF64748B),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),

          // Horizontal Portal Selectors
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: portals.map((portal) {
                final isSelected = _selectedPortal == portal;

                final IconData icon = () {
                  switch (portal) {
                    case 'GST Portal':
                      return LucideIcons.shieldCheck;
                    case 'Income Tax':
                      return LucideIcons.folder;
                    case 'TRACES':
                      return LucideIcons.fileSpreadsheet;
                    case 'MCA Portal':
                      return LucideIcons.landmark;
                    default:
                      return LucideIcons.hardHat;
                  }
                }();

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => setState(() => _selectedPortal = portal),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: 13,
                            color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            portal,
                            style: TextStyle(
                              color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF475569),
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),

          // Portal Username / Email
          Text(
            '$_selectedPortal Username / Email *',
            style: const TextStyle(
              color: Color(0xFF334155),
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _usernameControllers[_selectedPortal],
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF15803D),
              fontWeight: FontWeight.w500,
            ),
            decoration: _inputDecoration(),
          ),
          const SizedBox(height: 16),

          // Portal Password
          Text(
            '$_selectedPortal Password *',
            style: const TextStyle(
              color: Color(0xFF334155),
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _passwordControllers[_selectedPortal],
            obscureText: !_showPassword,
            style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
            decoration: _inputDecoration(),
          ),
          const SizedBox(height: 10),

          // Show Password & Status Row
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 20,
                    width: 20,
                    child: Checkbox(
                      value: _showPassword,
                      activeColor: const Color(0xFF2563EB),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                      onChanged: (val) {
                        setState(() {
                          _showPassword = val ?? false;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _showPassword = !_showPassword;
                      });
                    },
                    child: const Text(
                      'Show Password',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF334155),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Status: ',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  Icon(
                    LucideIcons.circle,
                    size: 8,
                    color: currentCred.isShared
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    currentCred.sharedStatus,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: currentCred.isShared
                          ? const Color(0xFF166534)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Save & Share Button
          SizedBox(
            height: 42,
            child: ElevatedButton(
              onPressed: caState.isSubmitting ? null : _handleSavePortalCredentials,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                caState.isSubmitting
                    ? 'Saving...'
                    : 'Save & Share $_selectedPortal with CA',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Supported Portals Info Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('ℹ', style: TextStyle(fontSize: 13)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Compliance & Tax Portals Supported',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),
                _InfoBullet(
                  title: 'Income Tax Portal:',
                  body: ' File income tax returns and view tax credits (Form 26AS/AIS).',
                ),
                SizedBox(height: 6),
                _InfoBullet(
                  title: 'TRACES Portal:',
                  body: ' Download official tax deduction (TDS) certificates.',
                ),
                SizedBox(height: 6),
                _InfoBullet(
                  title: 'MSFC / State GST Portals:',
                  body: ' Check state-level taxes or industrial loans if applicable.',
                ),
                SizedBox(height: 6),
                _InfoBullet(
                  title: 'MCA Portal:',
                  body: ' File company annual returns, ROC compliance & Director Identification (DIN).',
                ),
                SizedBox(height: 6),
                _InfoBullet(
                  title: 'EPFO / ESIC Portals:',
                  body: ' Employee Provident Fund & Social Security labor law compliance.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // CARD 4: Professional Service Payment History
  // ═══════════════════════════════════════════════════════════════
  Widget _buildPaymentHistoryCard() {
    final paymentsAsync = ref.read(caStateProvider).payments;
    final payments = paymentsAsync.data;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text('💳', style: TextStyle(fontSize: 16)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Professional Service Payment History',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (paymentsAsync.isLoading && payments.isEmpty)
            _buildCaInlineState(
              isLoading: true,
              error: null,
              hasData: false,
              onRetry: () => ref.read(caStateProvider.notifier).fetchPayments(force: true),
              emptyTitle: 'No payment history recorded yet.',
              emptySubtitle: '',
            )
          else if (paymentsAsync.error != null && payments.isEmpty)
            _buildCaInlineState(
              isLoading: false,
              error: paymentsAsync.error,
              hasData: false,
              onRetry: () => ref.read(caStateProvider.notifier).fetchPayments(force: true),
              emptyTitle: 'No payment history recorded yet.',
              emptySubtitle: '',
            )
          else if (payments.isEmpty)
            Container(
              height: 120,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                'No payment history recorded yet.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF94A3B8),
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else
            Column(
              children: payments.map((p) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${p.invoiceNumber} • ${p.accountant}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                            ),
                            Text(
                              '${p.paymentDate} • ${p.paymentMethod} • ${p.transactionRef}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '₹${p.totalAmount.toStringAsFixed(0)} (${p.status})',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  void _showChatDialog(
    ({String id, String email, String name, String connectedAt, String role, bool isTeamMember}) partner,
  ) {
    if (partner.id.isEmpty) {
      AppSnackbar.show(context, 'Partner ID unavailable for chat.', type: SnackType.error);
      return;
    }
    ref.read(caStateProvider.notifier).fetchChatMessages(partner.id);
    final textCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final chatAsync = ref.watch(caStateProvider).chatMessages;
          return AlertDialog(
            title: Row(
              children: [
                const Icon(LucideIcons.messageSquare, size: 18, color: Color(0xFF166534)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Message ${partner.email.isNotEmpty ? partner.email : partner.name}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (chatAsync.isLoading && chatAsync.data.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (chatAsync.data.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 180),
                      child: ListView(
                        shrinkWrap: true,
                        children: chatAsync.data
                            .map(
                              (m) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  '${m.message} (${m.createdAt})',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: textCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Type your message to your FIN-PRO partner...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final msg = textCtrl.text.trim();
                  if (msg.isEmpty) return;
                  try {
                    await ref.read(caStateProvider.notifier).sendChatMessage(
                          receiverId: int.tryParse(partner.id) ?? partner.id,
                          message: msg,
                        );
                    textCtrl.clear();
                  } catch (e) {
                    if (mounted) {
                      AppSnackbar.show(context, e.toString(), type: SnackType.error);
                    }
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
                child: const Text('Send'),
              ),
            ],
          );
        },
      ),
    ).then((_) => textCtrl.dispose());
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      filled: true,
      fillColor: Colors.white,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
      ),
    );
  }
}

class _InfoBullet extends StatelessWidget {
  final String title;
  final String body;

  const _InfoBullet({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          TextSpan(
            text: body,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }
}

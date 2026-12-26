import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../widgets/app_ui_kit.dart';
import '../audit_center/providers/ca_state_provider.dart';
import '../widgets/client_connection_requests_card.dart';
import '../widgets/request_document_dialog.dart';
import '../widgets/assign_task_dialog.dart';
import '../widgets/register_client_dialog.dart';
import '../widgets/invite_team_dialog.dart';
import '../widgets/verify_icai_dialog.dart';
import '../widgets/fin_pro_tds_dialogs.dart';
import '../widgets/fin_pro_audit_engines.dart';
import '../../../widgets/bento/bento.dart';
import '../models/archived_auditor_roles.dart';

class _TabItem {
  final String label;
  final IconData icon;
  _TabItem(this.label, this.icon);
}

class _StatutoryAuditSubTrack {
  final String subTrack;
  final String section;
  final String mandatoryRules;
  final String caroClause;
  final String deliverable;
  final String objective;

  const _StatutoryAuditSubTrack({
    required this.subTrack,
    required this.section,
    required this.mandatoryRules,
    required this.caroClause,
    required this.deliverable,
    required this.objective,
  });
}

class _StatutoryAuditModule {
  final String title;
  final String description;
  final List<_StatutoryAuditSubTrack> subTracks;

  const _StatutoryAuditModule({
    required this.title,
    required this.description,
    required this.subTracks,
  });
}

class _TaxAuditSubTrack {
  final String subTrack;
  final String actSection;
  final String rules;
  final String form3cdClause;
  final String deliverable;
  final String objective;

  const _TaxAuditSubTrack({
    required this.subTrack,
    required this.actSection,
    required this.rules,
    required this.form3cdClause,
    required this.deliverable,
    required this.objective,
  });
}

class _TaxAuditModule {
  final String title;
  final String description;
  final List<_TaxAuditSubTrack> subTracks;

  const _TaxAuditModule({
    required this.title,
    required this.description,
    required this.subTracks,
  });
}


class AuditHubPage extends ConsumerStatefulWidget {
  const AuditHubPage({super.key});

  @override
  ConsumerState<AuditHubPage> createState() => AuditHubPageState();
}

class AuditHubPageState extends ConsumerState<AuditHubPage> with SingleTickerProviderStateMixin {
  @visibleForTesting
  void setTestState({
    int? activeAdvisoryTab,
    int? selectedAuditorIndex,
    int? activeSubTab,
    bool? showTeamRequests,
    bool? showClientRequests,
  }) {
    setState(() {
      if (activeAdvisoryTab != null) _activeAdvisoryTab = activeAdvisoryTab;
      if (selectedAuditorIndex != null) _selectedAuditorIndex = selectedAuditorIndex;
      if (activeSubTab != null) _activeSubTab = activeSubTab;
      if (showTeamRequests != null) _showTeamRequests = showTeamRequests;
      if (showClientRequests != null) _showClientRequests = showClientRequests;
    });
  }

  final int _activeWorkplace = 1; // 1: FIN-PRO Firm
  int _activeAdvisoryTab = 0; // 0: Home, 1: Clients, 2: Tasks, 3: Teams, 4: Time Tracking, 5: Workpaper, 6: Auditor Suite, 7: consult, 8: Reports, 9: Senior CA
  int _selectedAuditorIndex = 0; // 0: Statutory, 1: Tax, 2: Internal, 3: Cost, 4: Secretarial, 5: Forensic
  int _activeSubTab = 0; // Sub-tab index
  bool _showTeamRequests = false;
  bool _showClientRequests = false;
  Map<String, dynamic>? _selectedLedgerRequest;
  String _clientSearchQuery = '';
  String _selectedAuditTaxpayerFilter = 'All Taxpayers';
  final List<Map<String, dynamic>> _outboundDocumentRequests = [];

  final List<Map<String, dynamic>> _localClients = [];
  List<Map<String, dynamic>> get _taxpayerClients {
    final liveClients = ref.read(caStateProvider).clients.data.map((c) {
      return <String, dynamic>{
        'id': c.id,
        'name': c.name.isNotEmpty ? c.name : c.email,
        'email': c.email,
        'regime': c.regime.isNotEmpty
            ? c.regime
            : (c.role.isNotEmpty ? c.role : '—'),
        'estIncome': c.income > 0 ? '₹${c.income.round()}' : '—',
        'pendingFilings': c.pendingFilings > 0
            ? '${c.pendingFilings} Pending'
            : '✓ Up to date',
        'status': c.status,
      };
    });
    return [...liveClients, ..._localClients];
  }

  final List<Map<String, dynamic>> _localTasks = [];
  List<Map<String, dynamic>> get _practiceTasks {
    final liveTasks = ref.read(caStateProvider).tasks.data.map((t) {
      return <String, dynamic>{
        'id': t.id,
        'title': t.title,
        'client': t.clientName,
        'dueDate': t.dueDate,
        'priority': t.priority,
        'status': t.status,
      };
    });
    return [...liveTasks, ..._localTasks];
  }

  int get _timesheetCount => ref.read(caStateProvider).timesheets.data.length;

  String? _selectedWorkpaperClient;
  final TextEditingController _workpaperItemController = TextEditingController();
  final Map<String, List<Map<String, dynamic>>> _workpaperChecklists = {};

  List<Map<String, dynamic>> _getChecklistForClient(String clientName) {
    return _workpaperChecklists.putIfAbsent(
      clientName,
      () => [
        {
          'title':
              '1. Reconciliation of Form 26AS & AIS/TIS TDS matching with client ledgers',
          'done': false,
        },
        {
          'title':
              '2. GST Input Tax Credit (ITC) matching and inward invoice sync',
          'done': false,
        },
        {
          'title':
              '3. Verification of Section 80C, 80D receipts & insurance tax exclusions',
          'done': false,
        },
        {
          'title':
              '4. Capital Gains Statement valuation matching (Mutual funds & equity logs)',
          'done': false,
        },
        {
          'title':
              '5. Presumptive Business verification under Sec 44AD turnover checks',
          'done': false,
        },
      ],
    );
  }

  final List<Map<String, String>> _localPracticeActivities = [];
  List<Map<String, String>> get _practiceActivities {
    final live = ref.read(caStateProvider).tasks.data.map((t) {
      return <String, String>{
        'title':
            '${t.status}: "${t.title}"${t.clientName.isNotEmpty ? " for ${t.clientName}" : ""}',
        'subtitle': t.dueDate.isNotEmpty ? 'Due ${t.dueDate}' : '',
      };
    });
    return [...live, ..._localPracticeActivities];
  }

  final List<Map<String, String>> _localRule11gAuditLogs = [];
  List<Map<String, String>> get _rule11gAuditLogs {
    final live = ref.read(caStateProvider).rule11Logs.data.map((l) {
      return <String, String>{
        'timestamp': (l['created_at'] ?? l['timestamp'] ?? '').toString(),
        'action': (l['action'] ?? l['event'] ?? '').toString(),
        'actor': (l['actor'] ?? l['user_email'] ?? '').toString(),
        'client': (l['client_name'] ?? l['client'] ?? 'All Taxpayers').toString(),
      };
    });
    return [...live, ..._localRule11gAuditLogs];
  }
  final List<Map<String, dynamic>> _tdsCalculationHistory = [];
  final TextEditingController _seniorCaSubjectCtrl = TextEditingController();
  final TextEditingController _seniorCaQueryCtrl = TextEditingController();
  String _seniorCaClientContext = 'General Advisory';

  final TextEditingController _emailController = TextEditingController();

  // ICAI Verification & Accreditation State (hydrated from /ca/icai-verification)
  bool _isIcaiVerified = false;
  String _caFullName = '';
  String _icaiMembershipNo = '';
  String _memberDesignation = 'Associate Member (ACA)';
  String _firmPracticeName = '';
  String _icaiChapter = 'Southern India Regional Council (SIRC)';

  String get _memberDesignationShort {
    if (_memberDesignation.contains('FCA')) return 'FCA';
    if (_memberDesignation.contains('ACA')) return 'ACA';
    return _memberDesignation;
  }

  String get _icaiChapterShort {
    if (_icaiChapter.contains('SIRC')) return 'SIRC Chapter';
    if (_icaiChapter.contains('WIRC')) return 'WIRC Chapter';
    if (_icaiChapter.contains('NIRC')) return 'NIRC Chapter';
    if (_icaiChapter.contains('EIRC')) return 'EIRC Chapter';
    if (_icaiChapter.contains('CIRC')) return 'CIRC Chapter';
    return _icaiChapter;
  }

  // Frontend displays strictly "Statutory Financial Auditor" and "Tax Auditor"
  // Other auditor roles are preserved in `../models/archived_auditor_roles.dart`
  final List<String> _auditorRoles = List.from(kActiveAuditorRoles);

  late final List<_TabItem> _advisoryTabs = [
    _TabItem('Home', LucideIcons.home),
    _TabItem('Clients', LucideIcons.users),
    _TabItem('Tasks', LucideIcons.checkSquare),
    _TabItem('Teams', LucideIcons.userCheck),
    _TabItem('Time Tracking', LucideIcons.clock),
    _TabItem('Workpaper', LucideIcons.fileText),
    _TabItem('Statutory Financial Auditor', LucideIcons.briefcase),
    _TabItem('consult', LucideIcons.wallet),
    _TabItem('Reports', LucideIcons.barChart2),
    _TabItem('Senior CA', LucideIcons.userCheck),
  ];

  void _selectAuditorRole(int index) {
    setState(() {
      _selectedAuditorIndex = index;
      _activeAdvisoryTab = 0;
      _activeSubTab = 0;
      _showTeamRequests = false;
      _showClientRequests = false;
      _selectedLedgerRequest = null;
      final roleName = getAuditorRoleShortName(index);
      _advisoryTabs[6] = _TabItem(roleName, LucideIcons.briefcase);
    });
  }

  String _getAuditorRoleDisplayName(int index) {
    return getAuditorRoleFullName(index);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(caStateProvider.notifier).initializeIfNeeded();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _workpaperItemController.dispose();
    _seniorCaSubjectCtrl.dispose();
    _seniorCaQueryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caState = ref.watch(caStateProvider);
    final icai = caState.icaiVerification.data;
    if (caState.icaiVerification.isLoaded) {
      _isIcaiVerified = icai.isVerified;
      if (icai.fullName.isNotEmpty) _caFullName = icai.fullName;
      if (icai.membershipNumber.isNotEmpty) {
        _icaiMembershipNo = icai.membershipNumber;
      }
      if (icai.firmName.isNotEmpty) _firmPracticeName = icai.firmName;
      if (icai.associateFellow.isNotEmpty) {
        _memberDesignation = icai.associateFellow;
      }
      if (icai.region.isNotEmpty) _icaiChapter = icai.region;
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 950;
    final isDesktop = !isMobile || screenWidth >= 950 || AppColors.isDesktopPlatform(context);
    const isFirmWorkplace = true;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ─── TOP AUDITOR ROLE PILL BAR (Matches Screenshot) ───
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 14 : 24,
                isMobile ? 12 : 16,
                isMobile ? 14 : 24,
                0,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _buildTopAuditorCard(isMobile),
              ),
            ),
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 12),
          ),

          // ─── CARD 2: TOP ADVISORY TABS CARD (EXACT TO REFERENCE IMAGES) ───
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 14 : 24,
                0,
                isMobile ? 14 : 24,
                0,
              ),
              child: _buildAdvisoryTabsBar(isMobile),
            ),
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 16),
          ),

          // ─── MAIN CONTENT AREA ───
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 24,
              0,
              isMobile ? 14 : 24,
              isMobile ? (MediaQuery.of(context).padding.bottom + 110) : 40,
            ),
            sliver: SliverToBoxAdapter(
              child: isDesktop
                  ? _buildMainContent(isMobile, isFirmWorkplace)
                  : _buildMainContent(isMobile, isFirmWorkplace)
                      .animate()
                      .fadeIn(duration: 500.ms, delay: 150.ms),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MACOS SOFT UI BENTO HERO
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMacOsBentoHero(bool isMobile) {
    return MacOsSoftUiBentoHero(
      title: 'Auditor & Advisory Workspace',
      mainValue: 'FIN-PRO Compliance Hub',
      subtitle: 'Statutory & tax audit modules, and ICAI digital workpapers',
      badgeText: _isIcaiVerified ? 'ICAI VERIFIED' : 'ACTIVE PRACTICE',
      badgeIcon: LucideIcons.shieldCheck,
      isMobile: isMobile,
      chips: [
        MacOsBentoHeroChip(
          label: 'Compliance Score',
          value: '98.5%',
          icon: LucideIcons.award,
          accentColor: const Color(0xFF166534),
        ),
        MacOsBentoHeroChip(
          label: 'Statutory Trackers',
          value: '12 Active',
          icon: LucideIcons.fileCheck,
          accentColor: const Color(0xFF2563EB),
        ),
        MacOsBentoHeroChip(
          label: 'Client Portfolios',
          value: '${_taxpayerClients.length} Taxpayers',
          icon: LucideIcons.building2,
          accentColor: const Color(0xFF7C3AED),
        ),
      ],
      trailingAction: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton.icon(
            onPressed: () => _showVerifyIcaDialog(context),
            icon: const Icon(LucideIcons.shieldCheck, size: 13),
            label: Text(_isIcaiVerified ? 'ICAI Details' : 'Verify ICAI', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF166534),
              side: const BorderSide(color: Color(0xFFBBF7D0)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () => showDialog(context: context, builder: (_) => const RegisterClientDialog()),
            icon: const Icon(LucideIcons.userPlus, size: 13),
            label: const Text('Add Client', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // HERO SUMMARY CARD WITH INTEGRATED 2 BUTTONS & ESSENTIAL STATS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildHeroSummary(bool isMobile, bool isMacOS) {
    return Container(
      margin: EdgeInsets.fromLTRB(isMobile ? 14 : 24, isMobile ? 12 : 16, isMobile ? 14 : 24, 0),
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
                      child: const Icon(LucideIcons.shieldCheck, color: Colors.white, size: 14),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'FIN-PRO AUDIT & COMPLIANCE',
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
                      'LIVE',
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

          const SizedBox(height: 14),

          // FIN-PRO Firm Advisory Workspace Banner
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(LucideIcons.userCheck, color: Colors.white, size: 14),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'FIN-PRO Firm Advisory Workspace',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isMobile ? 11.5 : 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Essential Necessary Stat Chips Only
          Row(
            children: [
              _buildHeroChip('Active Compliance Audits', '12 Active', isMobile),
              const SizedBox(width: 8),
              _buildHeroChip('Compliance Score', '98.5%', isMobile),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroChip(String label, String value, bool isMobile) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 14, vertical: isMobile ? 8 : 10),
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

  // ═══════════════════════════════════════════════════════════════
  // TOP AUDITOR ROLE PILL BAR (Matches Reference Image)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTopAuditorCard(bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(_auditorRoles.length, (index) {
            final isSelected = _selectedAuditorIndex == index;
            return Padding(
              padding: EdgeInsets.only(
                right: index < _auditorRoles.length - 1 ? 6 : 0,
              ),
              child: InkWell(
                onTap: () => _selectAuditorRole(index),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 12 : 16,
                    vertical: isMobile ? 8 : 9,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF14532D)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF4ADE80)
                              : const Color(0xFF94A3B8),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _auditorRoles[index],
                        style: TextStyle(
                          fontSize: isMobile ? 11.5 : 12.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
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

  // ignore: unused_element
  Widget _buildLegacyTopAuditorCard(bool isMobile) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ─── AUDITOR IDENTITY & ACCREDITATION STRIP (APPROACH 1) ───
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 12 : 16,
              vertical: isMobile ? 10 : 12,
            ),
            decoration: BoxDecoration(
              color: _isIcaiVerified ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isIcaiVerified ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0),
                width: 1.2,
              ),
            ),
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: _isIcaiVerified ? const Color(0xFFDCFCE7) : const Color(0xFFEFF6FF),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _isIcaiVerified ? const Color(0xFF86EFAC) : const Color(0xFFBFDBFE),
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                _isIcaiVerified ? LucideIcons.badgeCheck : LucideIcons.userCheck,
                                size: 19,
                                color: _isIcaiVerified ? const Color(0xFF15803D) : const Color(0xFF2563EB),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      _isIcaiVerified
                                          ? '$_caFullName ($_memberDesignationShort)'
                                          : 'Signing Partner / Auditor',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: _isIcaiVerified ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: _isIcaiVerified ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Text(
                                        _isIcaiVerified ? 'ICAI ACCREDITED' : 'VERIFICATION REQUIRED',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          color: _isIcaiVerified ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _isIcaiVerified
                                      ? 'M.No: $_icaiMembershipNo • Active COP • $_firmPracticeName • $_icaiChapterShort'
                                      : 'Verify ICAI membership & COP to enable automated UDIN generation & statutory e-filing.',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: _isIcaiVerified ? const Color(0xFF166534) : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (!_isIcaiVerified)
                        InkWell(
                          onTap: () => _showVerifyIcaDialog(context),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                            decoration: BoxDecoration(
                              color: const Color(0xFF056B43),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF056B43).withValues(alpha: 0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.shieldCheck, size: 15, color: Colors.white),
                                  SizedBox(width: 7),
                                  Text(
                                    'Verify ICAI Credentials',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        InkWell(
                          onTap: () => _showVerifyIcaDialog(context),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.checkCheck, size: 14, color: Color(0xFF166534)),
                                  SizedBox(width: 6),
                                  Text(
                                    'Credentials Verified',
                                    style: TextStyle(
                                      color: Color(0xFF166534),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  SizedBox(width: 6),
                                  Icon(LucideIcons.pencil, size: 11, color: Color(0xFF166534)),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  )
                : Row(
                    children: [
                      // Left: Signing Auditor Avatar & Status Icon
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: _isIcaiVerified ? const Color(0xFFDCFCE7) : const Color(0xFFEFF6FF),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _isIcaiVerified ? const Color(0xFF86EFAC) : const Color(0xFFBFDBFE),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            _isIcaiVerified ? LucideIcons.badgeCheck : LucideIcons.userCheck,
                            size: 19,
                            color: _isIcaiVerified ? const Color(0xFF15803D) : const Color(0xFF2563EB),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    _isIcaiVerified
                                        ? '$_caFullName ($_memberDesignationShort)'
                                        : 'Signing Partner / Auditor',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _isIcaiVerified ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: _isIcaiVerified ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    _isIcaiVerified ? 'ICAI ACCREDITED' : 'VERIFICATION REQUIRED',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: _isIcaiVerified ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _isIcaiVerified
                                  ? 'M.No: $_icaiMembershipNo • Active COP • $_firmPracticeName • $_icaiChapterShort'
                                  : 'Verify ICAI membership & COP to enable automated UDIN generation & statutory e-filing.',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: _isIcaiVerified ? const Color(0xFF166534) : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Right: Verify Button / Status Pill
                      if (!_isIcaiVerified)
                        InkWell(
                          onTap: () => _showVerifyIcaDialog(context),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                            decoration: BoxDecoration(
                              color: const Color(0xFF056B43),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF056B43).withValues(alpha: 0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.shieldCheck, size: 15, color: Colors.white),
                                SizedBox(width: 7),
                                Text(
                                  'Verify ICAI Credentials',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        InkWell(
                          onTap: () => _showVerifyIcaDialog(context),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.checkCheck, size: 14, color: Color(0xFF166534)),
                                SizedBox(width: 6),
                                Text(
                                  'Credentials Verified',
                                  style: TextStyle(
                                    color: Color(0xFF166534),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                                SizedBox(width: 6),
                                Icon(LucideIcons.pencil, size: 11, color: Color(0xFF166534)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: List.generate(_auditorRoles.length, (index) {
                final isSelected = _selectedAuditorIndex == index;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: InkWell(
                    onTap: () => _selectAuditorRole(index),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected ? const Color(0xFF166534) : const Color(0xFFE5E7EB),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFF166534) : const Color(0xFF9CA3AF),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _auditorRoles[index],
                            style: TextStyle(
                              color: isSelected ? const Color(0xFF166534) : const Color(0xFF4B5563),
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                              fontSize: isMobile ? 11.5 : 12.5,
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
        ],
      ),
    );
  }

  void _showVerifyIcaDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => VerifyIcaiDialog(
        initialName: _caFullName,
        initialFirm: _firmPracticeName,
        initialRegNo: _icaiMembershipNo,
        initialDesignation: _memberDesignation,
        initialChapter: _icaiChapter,
        onVerified: (name, firm, regNo, designation, chapter) {
          setState(() {
            _isIcaiVerified = true;
            _caFullName = name;
            _firmPracticeName = firm;
            _icaiMembershipNo = regNo;
            _memberDesignation = designation;
            _icaiChapter = chapter;
          });
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // STATUTORY FINANCIAL AUDIT SUITE CARD (EXACT TO IMAGES)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildAuditorSuiteTab(bool isMobile) {
    final subTabs = _getSuiteSubTabs();
    final isTaxAudit = _selectedAuditorIndex == 1;

    if (_selectedAuditorIndex == 0 || _selectedAuditorIndex == 1) {
      final activeSub = _activeSubTab >= subTabs.length ? 0 : _activeSubTab;
      if (activeSub == 1) return _buildSmartVouching(isMobile);
      if (activeSub == 2) return _buildFixedAssetDepreciation(isMobile);
      if (activeSub == 3) return _buildDirectBankBRS(isMobile);
      if (_selectedAuditorIndex == 0 &&
          activeSub >= 4 &&
          activeSub < 4 + _statutoryAuditModules.length) {
        return _buildRuleBookSection(isMobile);
      }
      return _buildRule11gVault(isMobile);
    }

    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Suite Header & Core Deliverable
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isTaxAudit ? const Color(0xFFFEF3C7) : const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isTaxAudit ? const Color(0xFFFDE68A) : const Color(0xFFDBEAFE)),
                ),
                child: Icon(
                  LucideIcons.fileText,
                  color: isTaxAudit ? const Color(0xFFD97706) : const Color(0xFF2563EB),
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _getSuiteTitle(),
                          style: TextStyle(
                            fontSize: isMobile ? 16 : 18,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF111827),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isTaxAudit ? const Color(0xFFFEF3C7) : const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: isTaxAudit ? const Color(0xFFFDE68A) : const Color(0xFFBFDBFE)),
                          ),
                          child: Text(
                            _getSuiteBadge(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isTaxAudit ? const Color(0xFFB45309) : const Color(0xFF1D4ED8),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _getSuiteSubtitle(),
                      style: TextStyle(
                        fontSize: isMobile ? 12 : 13,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Deliverable Box (full-featured pill on its own line)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('📦 ', style: TextStyle(fontSize: 13)),
                Flexible(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(
                          text: 'Core Deliverable: ',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            color: Color(0xFF374151),
                          ),
                        ),
                        TextSpan(
                          text: _getCoreDeliverableText(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            color: Color(0xFF111827),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Sub-Tabs Bar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: List.generate(subTabs.length, (index) {
                final activeSub = _activeSubTab >= subTabs.length ? 0 : _activeSubTab;
                final isSubSelected = activeSub == index;

                Color activeBorderColor;
                Color activeTextColor;
                if (isTaxAudit) {
                  if (index == 0) {
                    activeBorderColor = const Color(0xFFD97706);
                    activeTextColor = const Color(0xFFD97706);
                  } else if (index == 1 || index == 2) {
                    activeBorderColor = const Color(0xFF2563EB);
                    activeTextColor = const Color(0xFF2563EB);
                  } else if (index == 3) {
                    activeBorderColor = const Color(0xFFD97706);
                    activeTextColor = const Color(0xFFD97706);
                  } else if (index == 4) {
                    activeBorderColor = const Color(0xFF2563EB);
                    activeTextColor = const Color(0xFFD97706);
                  } else {
                    activeBorderColor = const Color(0xFFD97706);
                    activeTextColor = const Color(0xFFD97706);
                  }
                } else {
                  activeBorderColor = const Color(0xFF2563EB);
                  activeTextColor = const Color(0xFF2563EB);
                }

                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: InkWell(
                    onTap: () => setState(() => _activeSubTab = index),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSubSelected ? activeBorderColor : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        subTabs[index],
                        style: TextStyle(
                          fontSize: isMobile ? 12 : 13,
                          fontWeight: isSubSelected ? FontWeight.w700 : FontWeight.w600,
                          color: isSubSelected ? activeTextColor : const Color(0xFF4B5563),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          const SizedBox(height: 20),

          // Active Sub-Tab View
          Builder(
            builder: (context) {
              final activeSub = _activeSubTab >= subTabs.length ? 0 : _activeSubTab;
              if (_selectedAuditorIndex == 0) {
                if (activeSub == 0) return _buildRule11gVault(isMobile);
                if (activeSub == 1) return _buildSmartVouching(isMobile);
                if (activeSub == 2) return _buildFixedAssetDepreciation(isMobile);
                if (activeSub == 3) return _buildDirectBankBRS(isMobile);
                if (activeSub >= 4 && activeSub < 4 + _statutoryAuditModules.length) {
                  return _buildStatutoryAuditModuleView(_statutoryAuditModules[activeSub - 4], isMobile, activeSub - 4);
                }
              } else if (_selectedAuditorIndex == 1) {
                if (activeSub == 0) return _buildTaxCashPaymentWatchdog(isMobile);
                if (activeSub == 1) return _buildTaxTdsTcsHub(isMobile);
                if (activeSub == 2) return _buildTaxClause44ExpenseBreakdown(isMobile);
                if (activeSub == 3) return _buildTaxMsmePaymentTracker(isMobile);
                if (activeSub == 4) return _buildTaxStatutoryDuesClock(isMobile);
                if (activeSub >= 5 && activeSub < 5 + _taxAuditModules.length) {
                  return _buildTaxAuditModuleView(_taxAuditModules[activeSub - 5], isMobile, activeSub - 5);
                }
              }
              return _buildGeneralAuditorSuiteContent(isMobile);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRuleBookSection(bool isMobile) {
    final activeModule = (_activeSubTab - 4).clamp(0, _statutoryAuditModules.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: List.generate(_statutoryAuditModules.length, (idx) {
              final isSelected = activeModule == idx;
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: InkWell(
                  onTap: () => setState(() => _activeSubTab = 4 + idx),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 12 : 16,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF2563EB)
                            : const Color(0xFFE2E8F0),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Text(
                      _statutoryAuditModules[idx].title,
                      style: TextStyle(
                        fontSize: isMobile ? 11.5 : 12.5,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w600,
                        color: isSelected
                            ? const Color(0xFF2563EB)
                            : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 16),
        _buildStatutoryAuditModuleView(
          _statutoryAuditModules[activeModule],
          isMobile,
          activeModule,
        ),
      ],
    );
  }

  // ─── SUB-TAB 0: RULE 11(g) VAULT & CERTIFICATE (IMAGE 1 & 5) ───
  Widget _buildRule11gVault(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);
    final downloadButton = InkWell(
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Downloading Rule 11(g) Audit Trail Certificate PDF...'),
            backgroundColor: Color(0xFF1D4ED8),
          ),
        );
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1D4ED8),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.download, size: 14, color: Colors.white),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                '1-Click Rule 11(g) Report (.PDF)',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );

    const titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('🛡️', style: TextStyle(fontSize: 15)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Immutable Rule 11(g) Audit-Log Vault & Certificate',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 4),
        Text(
          'Append-only, tamper-evident datastore logging all voucher creations, modifications, and deletions with field-level diffs.',
          style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMacOS && isMobile) ...[
            titleColumn,
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: downloadButton),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(child: titleColumn),
                const SizedBox(width: 16),
                downloadButton,
              ],
            ),
          ],

          const SizedBox(height: 18),

          // Monospaced Console Log Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '[SYSTEM STATUS] Rule 11(g) Audit Logging: ACTIVE & IMMUTABLE (Zero Downtime / Zero Tampering)',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: Color(0xFF15803D),
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  '• 2026-09-09 14:22:01 | User: accounts@bnxmail.com | Table: vouchers | Action: UPDATE | Field: amount | old: ₹45,000 → new: ₹50,000\n'
                  '• 2026-09-09 11:15:40 | User: admin@bnxmail.com | Table: ledger_entries | Action: CREATE | Record ID: #8912 | Status: Verified\n'
                  '• 2026-09-08 17:04:12 | User: audit_user@bnxmail.com | Table: invoices | Action: DELETE (Soft) | Record ID: #4401 | Reason: Cancelled',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: Color(0xFF374151),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── SUB-TAB 1: SMART VOUCHING & SAMPLER (IMAGE 2) ───
  Widget _buildSmartVouching(bool isMobile) {
    return SmartVouchingEngineCard(isMobile: isMobile);
  }

  // ─── SUB-TAB 2: FIXED ASSET & DEPRECIATION (IMAGE 3) ───
  Widget _buildFixedAssetDepreciation(bool isMobile) {
    return FixedAssetDepreciationCard(
      isMobile: isMobile,
      clientNames: _taxpayerClients.map((c) => c['name'].toString()).toList(),
    );
  }

  // ─── SUB-TAB 3: DIRECT BANK BRS ENGINE (IMAGE 4) ───
  Widget _buildDirectBankBRS(bool isMobile) {
    return DirectBankBrsEngineCard(
      isMobile: isMobile,
      clientNames: _taxpayerClients.map((c) => c['name'].toString()).toList(),
    );
  }

  // ignore: unused_element
  Widget _buildLegacySmartVouching(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);

    const titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(LucideIcons.search, size: 16, color: Color(0xFF4B5563)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Smart Vouching & Materiality Sampler',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 4),
        Text(
          '3-Way Match Verification (PO ↔ GRN ↔ Purchase Invoice) & Statistical Sampling Engine.',
          style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
        ),
      ],
    );

    final chips = [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: const Text(
          'Cutoff: > ₹50,000',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1D4ED8),
          ),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFA7F3D0)),
        ),
        child: const Text(
          '3-Way Match Rate: 98.4%',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Color(0xFF047857),
          ),
        ),
      ),
    ];

    final tableWidget = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Color(0xFFF9FAFB),
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: const Row(
              children: [
                Expanded(flex: 2, child: Text('PO Number', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563)))),
                Expanded(flex: 2, child: Text('GRN Ref', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563)))),
                Expanded(flex: 2, child: Text('Invoice Ref', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563)))),
                Expanded(flex: 2, child: Text('Amount', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563)))),
                Expanded(flex: 3, child: Text('3-Way Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563)))),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: const [
                Expanded(flex: 2, child: Text('PO-8821', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)))),
                Expanded(flex: 2, child: Text('GRN-4012', style: TextStyle(fontSize: 12.5, color: Color(0xFF166534)))),
                Expanded(flex: 2, child: Text('INV-9021', style: TextStyle(fontSize: 12.5, color: Color(0xFF374151)))),
                Expanded(flex: 2, child: Text('₹1,25,000', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF111827)))),
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Icon(LucideIcons.check, size: 14, color: Color(0xFF15803D)),
                      SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Matched (Qty & Rate)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF15803D)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: const Row(
              children: [
                Expanded(flex: 2, child: Text('PO-8840', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)))),
                Expanded(flex: 2, child: Text('GRN-4029', style: TextStyle(fontSize: 12.5, color: Color(0xFF166534)))),
                Expanded(flex: 2, child: Text('INV-9055', style: TextStyle(fontSize: 12.5, color: Color(0xFF374151)))),
                Expanded(flex: 2, child: Text('₹68,000', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF111827)))),
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Icon(LucideIcons.triangleAlert, size: 14, color: Color(0xFFDC2626)),
                      SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Rate Discrepancy (2.5% spike)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFFDC2626)),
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

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMacOS && isMobile) ...[
            titleColumn,
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: chips,
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(child: titleColumn),
                const SizedBox(width: 16),
                Row(
                  children: [
                    chips[0],
                    const SizedBox(width: 10),
                    chips[1],
                  ],
                ),
              ],
            ),
          ],

          const SizedBox(height: 18),

          if (!isMacOS && isMobile)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 750,
                child: tableWidget,
              ),
            )
          else
            tableWidget,
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _buildLegacyFixedAssetDepreciation(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Row(
                children: [
                  Text('📓', style: TextStyle(fontSize: 15)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Fixed Asset & Depreciation Engine',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 4),
              Text(
                'Auto-computes Companies Act 2013 Sched II (Useful life) vs Income Tax Act (Block of assets).',
                style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
            ],
          ),

          const SizedBox(height: 20),

          if (isMobile)
            Column(
              children: [
                _buildDepreciationMetricCard(
                  'COMPANIES ACT SCHED II (SLM/WDV)',
                  '₹1,42,000',
                  const Color(0xFF2563EB),
                ),
                const SizedBox(height: 12),
                _buildDepreciationMetricCard(
                  'INCOME TAX ACT (BLOCK OF ASSETS)',
                  '₹1,68,500',
                  const Color(0xFF15803D),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: _buildDepreciationMetricCard(
                    'COMPANIES ACT SCHED II (SLM/WDV)',
                    '₹1,42,000',
                    const Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildDepreciationMetricCard(
                    'INCOME TAX ACT (BLOCK OF ASSETS)',
                    '₹1,68,500',
                    const Color(0xFF15803D),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDepreciationMetricCard(String title, String amount, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Color(0xFF6B7280),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            amount,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _buildLegacyDirectBankBRS(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Row(
                children: [
                  Text('🏛️', style: TextStyle(fontSize: 15)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Direct Bank Reconciliation (BRS) Engine',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 4),
              Text(
                'Reconciles bank statement feeds against system ledgers with unpresented cheque tracking.',
                style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
            ],
          ),

          const SizedBox(height: 20),

          if (isMobile)
            Column(
              children: [
                _buildBRSMetricCard('Unpresented Cheques', '₹1,24,000', const Color(0xFFD97706)),
                const SizedBox(height: 12),
                _buildBRSMetricCard('Uncleared Deposits', '₹85,000', const Color(0xFF2563EB)),
                const SizedBox(height: 12),
                _buildBRSMetricCard('Net BRS Discrepancy', '₹0.00 (Reconciled)', const Color(0xFF15803D)),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: _buildBRSMetricCard('Unpresented Cheques', '₹1,24,000', const Color(0xFFD97706)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _buildBRSMetricCard('Uncleared Deposits', '₹85,000', const Color(0xFF2563EB)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _buildBRSMetricCard('Net BRS Discrepancy', '₹0.00 (Reconciled)', const Color(0xFF15803D)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildBRSMetricCard(String title, String amount, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            amount,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }



  // ═══════════════════════════════════════════════════════════════
  // TAX AUDIT & FORM 3CD HUB (5 SUB-TABS EXACT TO IMAGES)
  // ═══════════════════════════════════════════════════════════════

  // ─── TAX SUB-TAB 0: SEC 40A(3) CASH PAYMENT WATCHDOG (IMAGE 1) ───
  Widget _buildTaxCashPaymentWatchdog(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);

    const titleWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('📕', style: TextStyle(fontSize: 14)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Section 40A(3) Cash Payment Watchdog',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 4),
        Text(
          'Flags aggregate daily cash payments to a single vendor subject to tax disallowance under Sec 40A(3).',
          style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
        ),
      ],
    );

    final thresholdBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFECDD3)),
      ),
      child: const Text(
        'Threshold: > ₹10,000 / Day / Party',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFFE11D48),
        ),
      ),
    );

    final alertIcon = Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFFECDD3)),
      ),
      child: const Icon(LucideIcons.alertTriangle, color: Color(0xFFE11D48), size: 16),
    );

    final alertTextContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Vendor: Balaji Heavy Roadways',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
          ),
        ),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            children: const [
              TextSpan(
                text: 'Date: 2026-08-18 | Total Cash: ',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)),
              ),
              TextSpan(
                text: '₹38,200',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFBE123C),
                ),
              ),
              TextSpan(
                text: ' across 1 vouchers (VCH-8411)',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)),
              ),
            ],
          ),
        ),
      ],
    );

    final disallowedBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'DISALLOWED u/s 40A(3)',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFFBE123C),
          letterSpacing: 0.3,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Top Watchdog Header Box
        Container(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: isMobile ? 12 : 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: (!isMacOS && isMobile)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleWidget,
                    const SizedBox(height: 10),
                    thresholdBadge,
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(child: titleWidget),
                    const SizedBox(width: 12),
                    thresholdBadge,
                  ],
                ),
        ),

        const SizedBox(height: 14),

        // 2. Disallowed Alert Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1F2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFECDD3)),
          ),
          child: (!isMacOS && isMobile)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        alertIcon,
                        const SizedBox(width: 10),
                        Flexible(child: disallowedBadge),
                      ],
                    ),
                    const SizedBox(height: 8),
                    alertTextContent,
                  ],
                )
              : Row(
                  children: [
                    alertIcon,
                    const SizedBox(width: 12),
                    Expanded(child: alertTextContent),
                    disallowedBadge,
                  ],
                ),
        ),

        const SizedBox(height: 14),

        // 3. SEC 40A(3) AUDIT INSPECTION LEDGER Table
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: (!isMacOS && isMobile)
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'SEC 40A(3) AUDIT INSPECTION LEDGER',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF374151),
                              letterSpacing: 0.5,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'FY 2025-2026 | Auto-aggregated by Date & Party',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: const [
                          Text(
                            'SEC 40A(3) AUDIT INSPECTION LEDGER',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF374151),
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            'FY 2025-2026 | Auto-aggregated by Date & Party',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
              ),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  dataRowMinHeight: 64,
                  dataRowMaxHeight: double.infinity,
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF9FAFB)),
                  headingTextStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4B5563),
                  ),
                  dataTextStyle: const TextStyle(fontSize: 12, color: Color(0xFF1F2937)),
                  horizontalMargin: 16,
                  columnSpacing: 24,
                  columns: const [
                    DataColumn(label: Text('Payment\nDate')),
                    DataColumn(label: Text('Party / Vendor Name')),
                    DataColumn(label: Text('PAN')),
                    DataColumn(label: Text('Voucher Nos')),
                    DataColumn(label: Text('Total Cash\nPaid (₹)')),
                    DataColumn(label: Text('Statutory\nLimit')),
                    DataColumn(label: Text('Status')),
                    DataColumn(label: Text('Action')),
                  ],
                  rows: [
                    // Row 1: Sharma Logistics
                    DataRow(
                      cells: [
                        const DataCell(Text('2026-09-\n02', style: TextStyle(fontSize: 11.5))),
                        DataCell(
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Text(
                                  'Sharma Logistics (Cash Payment)',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Note: Rule 6DD(g) - Payment made on bank holiday or\noffline rural banking unit',
                                  style: TextStyle(fontSize: 10.5, color: Color(0xFF047857)),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const DataCell(Text('AABCS99\n12E', style: TextStyle(fontSize: 11.5))),
                        const DataCell(Text('VCH-9012,\nVCH-9015', style: TextStyle(fontSize: 11.5))),
                        const DataCell(Text('₹18,500', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('₹10,000')),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFA7F3D0)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(LucideIcons.check, size: 12, color: Color(0xFF047857)),
                                SizedBox(width: 4),
                                Text(
                                  'EXEMPT u/r\n6DD',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF047857),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF10B981)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: const [
                                    Icon(LucideIcons.check, size: 12, color: Color(0xFF047857)),
                                    SizedBox(width: 4),
                                    Text(
                                      'Exempted',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF047857),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Remark',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: Color(0xFF9CA3AF),
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // Row 2: Balaji Heavy Roadways
                    DataRow(
                      cells: [
                        const DataCell(Text('2026-08-\n18', style: TextStyle(fontSize: 11.5))),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Balaji Heavy Roadways',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: const Color(0xFFDBEAFE)),
                                ),
                                child: const Text(
                                  'Transporter',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const DataCell(Text('AAHFB77\n14K', style: TextStyle(fontSize: 11.5))),
                        const DataCell(Text('VCH-8411')),
                        const DataCell(Text('₹38,200', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('₹35,000')),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'DISALLOWED',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFBE123C),
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFD1D5DB)),
                            ),
                            child: const Text(
                              'Exempt under Rule\n6DD',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF374151),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Row 3: Shree Sai Packing Materials
                    DataRow(
                      cells: [
                        const DataCell(Text('2026-08-\n25', style: TextStyle(fontSize: 11.5))),
                        const DataCell(
                          Text(
                            'Shree Sai Packing Materials',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                        ),
                        const DataCell(Text('AACSS44\n12L', style: TextStyle(fontSize: 11.5))),
                        const DataCell(Text('VCH-8650')),
                        const DataCell(Text('₹9,200', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('₹10,000')),
                        const DataCell(
                          Text(
                            'COMPLIANT',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF374151),
                            ),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFD1D5DB)),
                            ),
                            child: const Text(
                              'Exempt under Rule\n6DD',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF374151),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Row 4: National Highway Transport Corp
                    DataRow(
                      cells: [
                        const DataCell(Text('2026-07-\n14', style: TextStyle(fontSize: 11.5))),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'National Highway Transport Corp',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: const Color(0xFFDBEAFE)),
                                ),
                                child: const Text(
                                  'Transporter',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const DataCell(Text('AAACN22\n01P', style: TextStyle(fontSize: 11.5))),
                        const DataCell(Text('VCH-7910')),
                        const DataCell(Text('₹34,000', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('₹35,000')),
                        const DataCell(
                          Text(
                            'COMPLIANT',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF374151),
                            ),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFD1D5DB)),
                            ),
                            child: const Text(
                              'Exempt under Rule\n6DD',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF374151),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── TAX SUB-TAB 1: TDS/TCS HUB (CLAUSE 34) (IMAGE 2) ───
  Widget _buildTaxTdsTcsHub(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);
    final isCompact = !isMacOS && isMobile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Top Status Chips and Export Button
        isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(LucideIcons.check, size: 13, color: Color(0xFF047857)),
                            SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Sec 194C (Contractors) - ✓ Compliant',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF047857),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(LucideIcons.check, size: 13, color: Color(0xFF047857)),
                            SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Sec 194J (Professional) - ✓ Compliant',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF047857),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(LucideIcons.alertTriangle, size: 13, color: Color(0xFFB45309)),
                            SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Sec 194Q (Goods Purchase) - ⚠️ 1 Delay Deposit',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Exporting Form 3CD Clause 34 (.XLSX)...'),
                            backgroundColor: Color(0xFF2563EB),
                          ),
                        );
                      },
                      icon: const Icon(LucideIcons.fileSpreadsheet, size: 14, color: Colors.white),
                      label: const Text(
                        'Form 3CD Clause 34 - Ready to Export (.XLSX)',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(LucideIcons.check, size: 13, color: Color(0xFF047857)),
                              SizedBox(width: 5),
                              Text(
                                'Sec 194C (Contractors) - ✓ Compliant',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF047857),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(LucideIcons.check, size: 13, color: Color(0xFF047857)),
                              SizedBox(width: 5),
                              Text(
                                'Sec 194J (Professional) - ✓ Compliant',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF047857),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(LucideIcons.alertTriangle, size: 13, color: Color(0xFFB45309)),
                              SizedBox(width: 5),
                              Text(
                                'Sec 194Q (Goods Purchase) - ⚠️ 1 Delay Deposit',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  ElevatedButton.icon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Exporting Form 3CD Clause 34 (.XLSX)...'),
                          backgroundColor: Color(0xFF2563EB),
                        ),
                      );
                    },
                    icon: const Icon(LucideIcons.fileSpreadsheet, size: 14, color: Colors.white),
                    label: const Text(
                      'Form 3CD Clause 34 - Ready to Export (.XLSX)',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                  ),
                ],
              ),

        const SizedBox(height: 14),

        // 2. Statutory Disallowance Alert Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1F2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFECDD3)),
          ),
          child: isCompact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(LucideIcons.shieldAlert, color: Color(0xFFE11D48), size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: const [
                                TextSpan(
                                  text: 'Statutory Disallowance Alert: ',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFBE123C),
                                  ),
                                ),
                                TextSpan(
                                  text: 'Total 30% expenditure disallowed under Section 40(a)(ia) due to belated deposit: ',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFFBE123C)),
                                ),
                                TextSpan(
                                  text: '₹10,20,000.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFBE123C),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFECDD3)),
                      ),
                      child: const Text(
                        'Add back to P&L in 3CD',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFBE123C),
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    const Icon(LucideIcons.shieldAlert, color: Color(0xFFE11D48), size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: const [
                            TextSpan(
                              text: 'Statutory Disallowance Alert: ',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFBE123C),
                              ),
                            ),
                            TextSpan(
                              text: 'Total 30% expenditure disallowed under Section 40(a)(ia) due to belated deposit: ',
                              style: TextStyle(fontSize: 11.5, color: Color(0xFFBE123C)),
                            ),
                            TextSpan(
                              text: '₹10,20,000.',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFBE123C),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFECDD3)),
                      ),
                      child: const Text(
                        'Add back to P&L in 3CD',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFBE123C),
                        ),
                      ),
                    ),
                  ],
                ),
        ),

        const SizedBox(height: 14),

        // 3. FORM 3CD CLAUSE 34 MASTER SCHEDULE Table
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: isCompact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'FORM 3CD CLAUSE 34 MASTER SCHEDULE',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF374151),
                              letterSpacing: 0.5,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Statutory Due Date: Strict 7th of Following Month',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: const [
                          Text(
                            'FORM 3CD CLAUSE 34 MASTER SCHEDULE',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF374151),
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            'Statutory Due Date: Strict 7th of Following Month',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
              ),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  dataRowMinHeight: 60,
                  dataRowMaxHeight: double.infinity,
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF9FAFB)),
                  headingTextStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4B5563),
                  ),
                  dataTextStyle: const TextStyle(fontSize: 12, color: Color(0xFF1F2937)),
                  horizontalMargin: 16,
                  columnSpacing: 24,
                  columns: const [
                    DataColumn(label: Text('TDS Section')),
                    DataColumn(label: Text('Total Amount\nPaid/Credited')),
                    DataColumn(label: Text('Total Base\nDeductible')),
                    DataColumn(label: Text('Actual TDS\nDeducted')),
                    DataColumn(label: Text('Challan / Deposit\nDate')),
                    DataColumn(label: Text('Statutory Due\nDate')),
                    DataColumn(label: Text('Delay (Days)')),
                    DataColumn(label: Text('Disallowance Flag (30% u/s\n40(a)(ia))')),
                  ],
                  rows: [
                    // Row 1: Sec 194C
                    DataRow(
                      cells: [
                        DataCell(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Text('Sec 194C', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                              Text('Payments to Contractors & Sub-\nContractors', style: TextStyle(fontSize: 10.5, color: Color(0xFF6B7280))),
                            ],
                          ),
                        ),
                        const DataCell(Text('₹48,50,000')),
                        const DataCell(Text('₹48,50,000')),
                        const DataCell(Text('₹97,000', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('2026-08-05')),
                        const DataCell(Text('2026-08-07')),
                        const DataCell(Text('0 days (On-\nTime)', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF047857), fontSize: 11.5))),
                        const DataCell(Text('₹0.00 (Nil)', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 11.5))),
                      ],
                    ),
                    // Row 2: Sec 194J
                    DataRow(
                      cells: [
                        DataCell(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Text('Sec 194J', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                              Text('Fees for Professional & Technical\nServices', style: TextStyle(fontSize: 10.5, color: Color(0xFF6B7280))),
                            ],
                          ),
                        ),
                        const DataCell(Text('₹16,20,000')),
                        const DataCell(Text('₹16,20,000')),
                        const DataCell(Text('₹1,62,000', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('2026-08-06')),
                        const DataCell(Text('2026-08-07')),
                        const DataCell(Text('0 days (On-\nTime)', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF047857), fontSize: 11.5))),
                        const DataCell(Text('₹0.00 (Nil)', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 11.5))),
                      ],
                    ),
                    // Row 3: Sec 194Q
                    DataRow(
                      cells: [
                        DataCell(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Text('Sec 194Q', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                              Text('Purchase of Goods exceeding\n₹50 Lakhs', style: TextStyle(fontSize: 10.5, color: Color(0xFF6B7280))),
                            ],
                          ),
                        ),
                        const DataCell(Text('₹84,00,000')),
                        const DataCell(Text('₹34,00,000')),
                        const DataCell(Text('₹3,400', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('2026-08-19')),
                        const DataCell(Text('2026-08-07')),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              '+12 days',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
                            ),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              '₹10,20,000 (30%)',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFBE123C)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    // Row 4: Sec 194I(a)
                    DataRow(
                      cells: [
                        DataCell(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Text('Sec 194I(a)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                              Text('Rent of Plant, Machinery &\nEquipment', style: TextStyle(fontSize: 10.5, color: Color(0xFF6B7280))),
                            ],
                          ),
                        ),
                        const DataCell(Text('₹7,50,000')),
                        const DataCell(Text('₹7,50,000')),
                        const DataCell(Text('₹15,000', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('2026-08-07')),
                        const DataCell(Text('2026-08-07')),
                        const DataCell(Text('0 days (On-\nTime)', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF047857), fontSize: 11.5))),
                        const DataCell(Text('₹0.00 (Nil)', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 11.5))),
                      ],
                    ),
                    // Row 5: Sec 194H
                    DataRow(
                      cells: [
                        DataCell(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Text('Sec 194H', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                              Text('Commission or Brokerage', style: TextStyle(fontSize: 10.5, color: Color(0xFF6B7280))),
                            ],
                          ),
                        ),
                        const DataCell(Text('₹3,20,000')),
                        const DataCell(Text('₹3,20,000')),
                        const DataCell(Text('₹16,000', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('2026-08-04')),
                        const DataCell(Text('2026-08-07')),
                        const DataCell(Text('0 days (On-\nTime)', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF047857), fontSize: 11.5))),
                        const DataCell(Text('₹0.00 (Nil)', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 11.5))),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── TAX SUB-TAB 2: CLAUSE 44 EXPENSE BREAKDOWN (IMAGE 3) ───
  Widget _buildTaxClause44ExpenseBreakdown(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);

    Widget buildMetricCard({
      required String title,
      required String amount,
      required String subtitle,
      required Color indicatorColor,
      required Color amountColor,
    }) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 3.5,
                  height: 18,
                  decoration: BoxDecoration(
                    color: indicatorColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF4B5563),
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              amount,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: amountColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
            ),
          ],
        ),
      );
    }

    final card1 = buildMetricCard(
      title: 'GST EXEMPT SUPPLIES',
      amount: '₹4,20,000',
      subtitle: 'Nil-rated / Non-taxable',
      indicatorColor: const Color(0xFF10B981),
      amountColor: const Color(0xFF047857),
    );
    final card2 = buildMetricCard(
      title: 'COMPOSITION SCHEME',
      amount: '₹1,80,000',
      subtitle: 'Sec 10 Composition dealers',
      indicatorColor: const Color(0xFF3B82F6),
      amountColor: const Color(0xFF2563EB),
    );
    final card3 = buildMetricCard(
      title: 'REGISTERED ENTITIES',
      amount: '₹45,60,000',
      subtitle: 'Regular GST registered suppliers',
      indicatorColor: const Color(0xFF8B5CF6),
      amountColor: const Color(0xFF7C3AED),
    );
    final card4 = buildMetricCard(
      title: 'NON-REGISTERED ENTITIES',
      amount: '₹8,10,000',
      subtitle: 'Unregistered entities (URD)',
      indicatorColor: const Color(0xFFF59E0B),
      amountColor: const Color(0xFFD97706),
    );

    const titleMatrix = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'FORM 3CD CLAUSE 44 OFFICIAL EXPENDITURE MATRIX',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF374151),
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: 2),
        Text(
          'Break-up of total expenditure in respect of entities registered under GST vs unregistered entities.',
          style: TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
        ),
      ],
    );

    final exportButton = ElevatedButton.icon(
      onPressed: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Exporting Clause 44 Excel for Form 3CD...'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      },
      icon: const Icon(LucideIcons.downloadCloud, size: 14, color: Colors.white),
      label: const Text(
        'Export Clause 44 Excel for Form 3CD',
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF059669),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 0,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Metric Cards
        if (!isMacOS && isMobile)
          Column(
            children: [
              card1,
              const SizedBox(height: 10),
              card2,
              const SizedBox(height: 10),
              card3,
              const SizedBox(height: 10),
              card4,
            ],
          )
        else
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

        const SizedBox(height: 16),

        // 2. FORM 3CD CLAUSE 44 OFFICIAL EXPENDITURE MATRIX Table
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: (!isMacOS && isMobile)
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          titleMatrix,
                          const SizedBox(height: 10),
                          exportButton,
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(child: titleMatrix),
                          const SizedBox(width: 12),
                          exportButton,
                        ],
                      ),
              ),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  dataRowMinHeight: 56,
                  dataRowMaxHeight: double.infinity,
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF9FAFB)),
                  headingTextStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4B5563),
                  ),
                  dataTextStyle: const TextStyle(fontSize: 12, color: Color(0xFF1F2937)),
                  horizontalMargin: 16,
                  columnSpacing: 24,
                  columns: const [
                    DataColumn(label: Text('S\nl')),
                    DataColumn(label: Text('Expenditure Head (Col 1)')),
                    DataColumn(label: Text('Total Expenditure (Col\n2)')),
                    DataColumn(label: Text('Exempt (Col\n3)')),
                    DataColumn(label: Text('Composition (Col\n4)')),
                    DataColumn(label: Text('Other Registered (Col\n5)')),
                    DataColumn(label: Text('Total Registered (Col\n6)')),
                    DataColumn(label: Text('Non-Registered (Col\n7)')),
                  ],
                  rows: [
                    _buildClause44Row('1', 'Raw Materials & Consumables', '₹32,50,000', '₹1,50,000', '₹90,000', '₹26,00,000', '₹28,40,000', '₹4,10,000'),
                    _buildClause44Row('2', 'Freight, Cartage & Logistics', '₹8,40,000', '₹1,20,000', '₹0', '₹5,60,000', '₹6,80,000', '₹1,60,000'),
                    _buildClause44Row('3', 'Rent, Rates & Office Occupancy', '₹7,20,000', '₹0', '₹0', '₹6,40,000', '₹6,40,000', '₹80,000'),
                    _buildClause44Row('4', 'Legal & Professional Retainers', '₹4,60,000', '₹0', '₹45,000', '₹3,85,000', '₹4,30,000', '₹30,000'),
                    _buildClause44Row('5', 'Repairs & Machinery\nMaintenance', '₹3,80,000', '₹50,000', '₹45,000', '₹2,15,000', '₹3,10,000', '₹70,000'),
                    _buildClause44Row('6', 'Power, Fuel & Utilities', '₹3,20,000', '₹1,00,000', '₹0', '₹1,60,000', '₹2,60,000', '₹60,000'),
                    // Total Row
                    DataRow(
                      color: WidgetStateProperty.all(const Color(0xFFF9FAFB)),
                      cells: const [
                        DataCell(Text('')),
                        DataCell(
                          Text(
                            'TOTAL (FORM 3CD CLAUSE 44)',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                          ),
                        ),
                        DataCell(Text('₹59,70,000', style: TextStyle(fontWeight: FontWeight.w800))),
                        DataCell(Text('₹4,20,000', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF047857)))),
                        DataCell(Text('₹1,80,000', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF2563EB)))),
                        DataCell(Text('₹45,60,000', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF7C3AED)))),
                        DataCell(Text('₹51,60,000', style: TextStyle(fontWeight: FontWeight.w800))),
                        DataCell(Text('₹8,10,000', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFD97706)))),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  DataRow _buildClause44Row(
    String sl,
    String head,
    String total,
    String exempt,
    String composition,
    String otherReg,
    String totalReg,
    String nonReg,
  ) {
    return DataRow(
      cells: [
        DataCell(Text(sl, style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)))),
        DataCell(Text(head, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
        DataCell(Text(total, style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(Text(exempt)),
        DataCell(Text(composition)),
        DataCell(Text(otherReg)),
        DataCell(Text(totalReg, style: const TextStyle(fontWeight: FontWeight.w600))),
        DataCell(Text(nonReg)),
      ],
    );
  }

  // ─── TAX SUB-TAB 3: SEC 43B(h) MSME PAYMENT TRACKER (IMAGE 4) ───
  Widget _buildTaxMsmePaymentTracker(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Top Amber Banner Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: (!isMacOS && isMobile)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(LucideIcons.clock, color: Color(0xFFD97706), size: 18),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: const Text(
                              '[ 5 Days Remaining ]',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Micro Vendor: Precision Tools Pvt Ltd | Invoice Date: 2026-08-01 (40 Days Elapsed) | Limit: 45 Days',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF78350F),
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Payment must be settled within the statutory limit to avoid non-deductible tax disallowance under Section 43B(h).',
                      style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E)),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(LucideIcons.clock, color: Color(0xFFD97706), size: 18),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Micro Vendor: Precision Tools Pvt Ltd | Invoice Date: 2026-08-01 (40 Days Elapsed) | Limit: 45 Days',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF78350F),
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Payment must be settled within the statutory limit to avoid non-deductible tax disallowance under Section 43B(h).',
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Text(
                        '[ 5 Days Remaining ]',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ],
                ),
        ),

        const SizedBox(height: 16),

        // 2. Table: MSMED ACT SEC 15 & INCOME TAX SEC 43B(H) AGING LEDGER
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: (!isMacOS && isMobile)
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'MSMED ACT SEC 15 & INCOME TAX SEC 43B(H) AGING LEDGER',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF374151),
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Statutory Rule: Default 15 days without agreement / Maximum 45 days with written agreement.',
                            style: TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Exporting Section 43B(h) Disallowance Schedule...'),
                                    backgroundColor: Color(0xFFD97706),
                                  ),
                                );
                              },
                              icon: const Icon(LucideIcons.downloadCloud, size: 14, color: Colors.white),
                              label: const Text(
                                'Export Section 43B(h) Disallowance Schedule',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFD97706),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Text(
                                  'MSMED ACT SEC 15 & INCOME TAX SEC 43B(H) AGING LEDGER',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF374151),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Statutory Rule: Default 15 days without agreement / Maximum 45 days with written agreement.',
                                  style: TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Exporting Section 43B(h) Disallowance Schedule...'),
                                  backgroundColor: Color(0xFFD97706),
                                ),
                              );
                            },
                            icon: const Icon(LucideIcons.downloadCloud, size: 14, color: Colors.white),
                            label: const Text(
                              'Export Section 43B(h) Disallowance Schedule',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD97706),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
              ),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  dataRowMinHeight: 56,
                  dataRowMaxHeight: double.infinity,
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF9FAFB)),
                  headingTextStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4B5563),
                  ),
                  dataTextStyle: const TextStyle(fontSize: 12, color: Color(0xFF1F2937)),
                  horizontalMargin: 16,
                  columnSpacing: 22,
                  columns: const [
                    DataColumn(label: Text('Vendor Name')),
                    DataColumn(label: Text('MSME\nCategory')),
                    DataColumn(label: Text('Udyam Reg No')),
                    DataColumn(label: Text('Invoice No &\nDate')),
                    DataColumn(label: Text('Bill Amount\n(₹)')),
                    DataColumn(label: Text('Balance Due\n(₹)')),
                    DataColumn(label: Text('Statutory\nLimit')),
                    DataColumn(label: Text('Days\nElapsed')),
                    DataColumn(label: Text('Days\nRemaining')),
                    DataColumn(label: Text('Risk Status')),
                  ],
                  rows: [
                    // Row 1: Precision Tools Pvt Ltd
                    DataRow(
                      cells: [
                        const DataCell(Text('Precision Tools Pvt Ltd', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        DataCell(_buildMsmeCategoryBadge('Micro')),
                        const DataCell(Text('UDYAM-MH-03-\n0044912', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('INV-2026-PT-\n881\n2026-08-01', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('₹3,45,000')),
                        const DataCell(Text('₹3,45,000', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('45 Days')),
                        const DataCell(Text('40', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('5d', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFD97706)))),
                        DataCell(_buildMsmeRiskBadge('CRITICAL_DUE')),
                      ],
                    ),
                    // Row 2: Apex Micro Stampings
                    DataRow(
                      cells: [
                        const DataCell(Text('Apex Micro Stampings', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        DataCell(_buildMsmeCategoryBadge('Micro')),
                        const DataCell(Text('UDYAM-TN-02-\n0019283', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('AMS-9022\n2026-07-15', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('₹1,88,000')),
                        const DataCell(Text('₹1,88,000', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('45 Days')),
                        const DataCell(Text('57', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('-12d\n(Overdue)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFDC2626), fontSize: 11))),
                        DataCell(_buildMsmeRiskBadge('DISALLOWED_43BH')),
                      ],
                    ),
                    // Row 3: Kaveri Paper Converters
                    DataRow(
                      cells: [
                        const DataCell(Text('Kaveri Paper Converters', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        DataCell(_buildMsmeCategoryBadge('Small')),
                        const DataCell(Text('UDYAM-KR-08-\n0051142', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('KPC-1140\n2026-08-28', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('₹5,20,000')),
                        const DataCell(Text('₹5,20,000', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('15 Days')),
                        const DataCell(Text('13', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('2d', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFD97706)))),
                        DataCell(_buildMsmeRiskBadge('CRITICAL_DUE')),
                      ],
                    ),
                    // Row 4: Supreme Electro-Tech Controls
                    DataRow(
                      cells: [
                        const DataCell(Text('Supreme Electro-Tech\nControls', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        DataCell(_buildMsmeCategoryBadge('Small')),
                        const DataCell(Text('UDYAM-GJ-01-\n0078129', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('SETC-4091\n2026-08-20', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('₹2,90,000')),
                        const DataCell(Text('₹0', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('45 Days')),
                        const DataCell(Text('21', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('24d', style: TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(_buildMsmeRiskBadge('COMPLIANT')),
                      ],
                    ),
                    // Row 5: Shilpa Industrial Fasteners
                    DataRow(
                      cells: [
                        const DataCell(Text('Shilpa Industrial\nFasteners', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        DataCell(_buildMsmeCategoryBadge('Micro')),
                        const DataCell(Text('UDYAM-DL-05-\n0033190', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('SIF-6712\n2026-09-01', style: TextStyle(fontSize: 11))),
                        const DataCell(Text('₹1,42,000')),
                        const DataCell(Text('₹1,42,000', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('45 Days')),
                        const DataCell(Text('9', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('36d', style: TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(_buildMsmeRiskBadge('COMPLIANT')),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMsmeCategoryBadge(String cat) {
    final isMicro = cat == 'Micro';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isMicro ? const Color(0xFFEFF6FF) : const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: isMicro ? const Color(0xFFBFDBFE) : const Color(0xFFC7D2FE)),
      ),
      child: Text(
        cat,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: isMicro ? const Color(0xFF2563EB) : const Color(0xFF4F46E5),
        ),
      ),
    );
  }

  Widget _buildMsmeRiskBadge(String status) {
    Color bg;
    Color text;
    Color border;

    if (status == 'CRITICAL_DUE') {
      bg = const Color(0xFFFEF3C7);
      border = const Color(0xFFFDE68A);
      text = const Color(0xFFB45309);
    } else if (status == 'DISALLOWED_43BH') {
      bg = const Color(0xFFFEE2E2);
      border = const Color(0xFFFECACA);
      text = const Color(0xFFBE123C);
    } else {
      bg = const Color(0xFFECFDF5);
      border = const Color(0xFFA7F3D0);
      text = const Color(0xFF047857);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: border),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: text),
      ),
    );
  }

  // ─── TAX SUB-TAB 4: STATUTORY DUES CLOCK (PF/ESI) (IMAGE 5) ───
  Widget _buildTaxStatutoryDuesClock(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Top Header Box
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: (!isMacOS && isMobile)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Text('⏰', style: TextStyle(fontSize: 14)),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Statutory Dues Clock (Clause 20(b) of Form 3CD)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Strict 15th-of-next-month statutory clock for EPF and ESIC contributions under Section 36(1)(va) and Section 43B.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                    ),
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF1F2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFFECDD3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(LucideIcons.alertTriangle, size: 13, color: Color(0xFFE11D48)),
                              SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'Late Deposit Observed',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFE11D48),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Exporting Form 3CD Clause 20(b) Format...'),
                                  backgroundColor: Color(0xFF0F172A),
                                ),
                              );
                            },
                            icon: const Icon(LucideIcons.downloadCloud, size: 14, color: Colors.white),
                            label: const Text(
                              'Export Form 3CD Clause 20(b) Format',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F172A),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Row(
                            children: [
                              Text('⏰', style: TextStyle(fontSize: 14)),
                              SizedBox(width: 8),
                              Text(
                                'Statutory Dues Clock (Clause 20(b) of Form 3CD)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF111827),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Strict 15th-of-next-month statutory clock for EPF and ESIC contributions under Section 36(1)(va) and Section 43B.',
                            style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF1F2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFFECDD3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(LucideIcons.alertTriangle, size: 13, color: Color(0xFFE11D48)),
                              SizedBox(width: 5),
                              Text(
                                'Late Deposit Observed',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFE11D48),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Exporting Form 3CD Clause 20(b) Format...'),
                                backgroundColor: Color(0xFF0F172A),
                              ),
                            );
                          },
                          icon: const Icon(LucideIcons.downloadCloud, size: 14, color: Colors.white),
                          label: const Text(
                            'Export Form 3CD Clause 20(b) Format',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            elevation: 0,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),

        const SizedBox(height: 14),

        // 2. Disallowance Alert Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1F2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFECDD3)),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.shieldAlert, color: Color(0xFFE11D48), size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: const [
                      TextSpan(
                        text: 'Permanent Disallowance u/s 36(1)(va): ',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFBE123C),
                        ),
                      ),
                      TextSpan(
                        text: 'Total employee PF/ESI contributions delayed past the 15th statutory due date cannot be claimed: ',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFFBE123C)),
                      ),
                      TextSpan(
                        text: '₹31,800',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFBE123C),
                        ),
                      ),
                      TextSpan(
                        text: ' (SC Judgment in ',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFFBE123C)),
                      ),
                      TextSpan(
                        text: 'Checkmate Services P. Ltd.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: Color(0xFFBE123C),
                        ),
                      ),
                      TextSpan(
                        text: ').',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFFBE123C)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3. CLAUSE 20(B) MONTHLY STATUTORY DUES GRID Table
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: (!isMacOS && isMobile)
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'CLAUSE 20(B) MONTHLY STATUTORY DUES GRID',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF374151),
                              letterSpacing: 0.5,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'EPF (12% + 12%) | ESIC (0.75% + 3.25%)',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: const [
                          Text(
                            'CLAUSE 20(B) MONTHLY STATUTORY DUES GRID',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF374151),
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            'EPF (12% + 12%) | ESIC (0.75% + 3.25%)',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
              ),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  dataRowMinHeight: 60,
                  dataRowMaxHeight: double.infinity,
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF9FAFB)),
                  headingTextStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4B5563),
                  ),
                  dataTextStyle: const TextStyle(fontSize: 12, color: Color(0xFF1F2937)),
                  horizontalMargin: 16,
                  columnSpacing: 24,
                  columns: const [
                    DataColumn(label: Text('Month /\nPeriod')),
                    DataColumn(label: Text('Fund Nature')),
                    DataColumn(label: Text('Employee\nContribution (₹)')),
                    DataColumn(label: Text('Employer\nShare (₹)')),
                    DataColumn(label: Text('Statutory Due\nDate')),
                    DataColumn(label: Text('Actual Deposit\nDate')),
                    DataColumn(label: Text('Challan / TRRN\nRef')),
                    DataColumn(label: Text('Delay (Days)')),
                    DataColumn(label: Text('Disallowed u/s\n36(1)(va)')),
                  ],
                  rows: [
                    // Row 1: August 2026 EPF
                    _buildStatutoryDuesRow(
                      month: 'August\n2026',
                      fundName: 'EPF (Employees Provident\nFund)',
                      isEpf: true,
                      empContr: '₹1,45,000',
                      emprShare: '₹1,45,000',
                      dueDate: '2026-09-15',
                      actualDate: '2026-09-10',
                      ref: 'TRRN-8821901',
                      delay: '0 days (On-\nTime)',
                      isDelay: false,
                      disallowed: '₹0.00 (Nil)',
                      isDisallowed: false,
                    ),
                    // Row 2: August 2026 ESIC
                    _buildStatutoryDuesRow(
                      month: 'August\n2026',
                      fundName: 'ESIC (Employees State\nInsurance)',
                      isEpf: false,
                      empContr: '₹32,400',
                      emprShare: '₹1,39,800',
                      dueDate: '2026-09-15',
                      actualDate: '2026-09-11',
                      ref: 'ESIC-7740192',
                      delay: '0 days (On-\nTime)',
                      isDelay: false,
                      disallowed: '₹0.00 (Nil)',
                      isDisallowed: false,
                    ),
                    // Row 3: July 2026 EPF
                    _buildStatutoryDuesRow(
                      month: 'July 2026',
                      fundName: 'EPF (Employees Provident\nFund)',
                      isEpf: true,
                      empContr: '₹1,42,000',
                      emprShare: '₹1,42,000',
                      dueDate: '2026-08-15',
                      actualDate: '2026-08-14',
                      ref: 'TRRN-7719402',
                      delay: '0 days (On-\nTime)',
                      isDelay: false,
                      disallowed: '₹0.00 (Nil)',
                      isDisallowed: false,
                    ),
                    // Row 4: July 2026 ESIC (Delayed!)
                    _buildStatutoryDuesRow(
                      month: 'July 2026',
                      fundName: 'ESIC (Employees State\nInsurance)',
                      isEpf: false,
                      empContr: '₹31,800',
                      emprShare: '₹1,37,200',
                      dueDate: '2026-08-15',
                      actualDate: '2026-08-19',
                      ref: 'ESIC-6630129',
                      delay: '+4 days',
                      isDelay: true,
                      disallowed: '₹31,800',
                      isDisallowed: true,
                    ),
                    // Row 5: June 2026 EPF
                    _buildStatutoryDuesRow(
                      month: 'June 2026',
                      fundName: 'EPF (Employees Provident\nFund)',
                      isEpf: true,
                      empContr: '₹1,38,000',
                      emprShare: '₹1,38,000',
                      dueDate: '2026-07-15',
                      actualDate: '2026-07-12',
                      ref: 'TRRN-6629103',
                      delay: '0 days (On-\nTime)',
                      isDelay: false,
                      disallowed: '₹0.00 (Nil)',
                      isDisallowed: false,
                    ),
                    // Row 6: June 2026 ESIC
                    _buildStatutoryDuesRow(
                      month: 'June 2026',
                      fundName: 'ESIC (Employees State\nInsurance)',
                      isEpf: false,
                      empContr: '₹30,500',
                      emprShare: '₹1,31,500',
                      dueDate: '2026-07-15',
                      actualDate: '2026-07-13',
                      ref: 'ESIC-5510291',
                      delay: '0 days (On-\nTime)',
                      isDelay: false,
                      disallowed: '₹0.00 (Nil)',
                      isDisallowed: false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  DataRow _buildStatutoryDuesRow({
    required String month,
    required String fundName,
    required bool isEpf,
    required String empContr,
    required String emprShare,
    required String dueDate,
    required String actualDate,
    required String ref,
    required String delay,
    required bool isDelay,
    required String disallowed,
    required bool isDisallowed,
  }) {
    return DataRow(
      cells: [
        DataCell(Text(month, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5))),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isEpf ? const Color(0xFFEFF6FF) : const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: isEpf ? const Color(0xFFDBEAFE) : const Color(0xFFA7F3D0)),
            ),
            child: Text(
              fundName,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: isEpf ? const Color(0xFF2563EB) : const Color(0xFF047857),
              ),
            ),
          ),
        ),
        DataCell(Text(empContr)),
        DataCell(Text(emprShare)),
        DataCell(Text(dueDate, style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(Text(actualDate)),
        DataCell(Text(ref, style: const TextStyle(fontSize: 11.5))),
        DataCell(
          isDelay
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    delay,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFBE123C)),
                  ),
                )
              : Text(
                  delay,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF047857), fontSize: 11.5),
                ),
        ),
        DataCell(
          isDisallowed
              ? Text(disallowed, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFBE123C)))
              : Text(disallowed, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 11.5)),
        ),
      ],
    );
  }

  // ─── STATUTORY AUDIT MODULE DATA STRUCTURES ───
  static const List<_StatutoryAuditModule> _statutoryAuditModules = [
    // Module 1: Corporate Governance, Appointment & Pre-Audit Controls
    _StatutoryAuditModule(
      title: 'Module 1: Corporate Governance, Appointment & Pre-Audit Controls',
      description: 'Focuses on statutory auditor onboarding, legal tenure validity, rotation rules, and firm-level quality controls before audit field execution begins.',
      subTracks: [
        _StatutoryAuditSubTrack(
          subTrack: '1. Statutory Appointment & Tenure Registry',
          section: 'Section 139(1), Section 139(2)',
          mandatoryRules: 'Rule 3 & Rule 4 of Companies (Audit & Auditors) Rules, 2014',
          caroClause: 'Sec 143(3)(a) (Proper appointment & books)',
          deliverable: 'Form ADT-1',
          objective: 'Validating Board/AGM resolutions, 5-year tenure limits, mandatory CA firm rotation (5/10-year caps), and ROC filing timelines.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '2. Auditor Independence & Quality Review',
          section: 'Section 141(1), Section 141(3)',
          mandatoryRules: 'ICAI SQC 1; ICAI Code of Ethics (Revised 2020)',
          caroClause: 'Sec 141(3) Disqualification Review',
          deliverable: 'Form ADT-1 (Eligibility Certificate)',
          objective: 'Ensuring no financial interest, indebtedness (> ₹5L), or relative relationships disqualify the signing auditor under Section 141.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '3. Non-Audit Services Disallowance Audit',
          section: 'Section 144',
          mandatoryRules: 'Code of Ethics Part-1; NFRA Disciplinary Guidelines',
          caroClause: 'Sec 143(3) Statutory Disclosures',
          deliverable: 'Section 144 Independence Attestation Memo',
          objective: 'Certifying that the CA firm renders no prohibited services (bookkeeping, internal audit, investment banking, or outsourced financial services) to the client or its holding/subsidiary entities.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '4. Predecessor Auditor Resignation Review',
          section: 'Section 140(2), Section 140(3)',
          mandatoryRules: 'Rule 8 of Companies (Audit & Auditors) Rules, 2014; SA 300',
          caroClause: 'CARO 2020 Clause 3(xviii)',
          deliverable: 'Form ADT-3 Review Dossier',
          objective: 'Inspecting reasons, reservations, or disputes stated by the outgoing predecessor auditor in their resignation filing before accepting engagement.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '5. Statutory Engagement Contracting',
          section: 'Section 139',
          mandatoryRules: 'ICAI SA 210 (Agreeing the Terms of Audit Engagements)',
          caroClause: 'Standard Audit Framework Acceptance',
          deliverable: 'Signed ICAI SA 210 Engagement Letter',
          objective: 'Formalizing the audit scope, objective, management responsibilities, applicable financial reporting framework, and audit fee structure.',
        ),
      ],
    ),

    // Module 2: Substantive Asset Verification & Title Due Diligence
    _StatutoryAuditModule(
      title: 'Module 2: Substantive Asset Verification & Title Due Diligence',
      description: 'Focuses on physical and documentary verification of the balance sheet’s non-current and working assets, title holdings, and regulatory prohibitions.',
      subTracks: [
        _StatutoryAuditSubTrack(
          subTrack: '1. Property, Plant & Immovable Assets Registry',
          section: 'Section 143(1)(a)',
          mandatoryRules: 'Rule 3 of Companies (Accounts) Rules, 2014; Ind AS 16 / AS 10',
          caroClause: 'CARO 2020 Clause 3(i)(a), 3(i)(b), 3(i)(c)',
          deliverable: 'Schedule III PPE & Intangible Assets Schedule',
          objective: 'Auditing the Fixed Asset Register (FAR), physical count cycles, quantitative reconciliation, and confirming title deeds of all immovable properties stand strictly in the company’s legal name.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '2. Benami Property & Regulatory Proceedings',
          section: 'Prohibition of Benami Property Transactions Act, 1988',
          mandatoryRules: 'Section 2(8), Section 2(9)(D) of Benami Act; ICAI Guidance Note',
          caroClause: 'CARO 2020 Clause 3(i)(d)',
          deliverable: 'Benami Proceeding Disclosure Statement',
          objective: 'Verifying court proceedings or notices initiated against the company for holding Benami properties, confirming appropriate disclosure or liability provision in accounts.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '3. Inventory Physical Count & Discrepancies',
          section: 'Section 143(1)',
          mandatoryRules: 'ICAI SA 501 (Audit Evidence - Specific Considerations for Inventory)',
          caroClause: 'CARO 2020 Clause 3(ii)(a)',
          deliverable: 'Physical Stock Verification Sheet (SA 501)',
          objective: 'Assessing physical inventory verification procedures conducted by management and reporting material discrepancies exceeding 10% or more in aggregate for each class of stock.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '4. Bank Stock & Book Debt Reconciliations',
          section: 'Section 179, Section 180(1)(c)',
          mandatoryRules: 'RBI Master Directions on Working Capital; ICAI Guidance on Credit Facilities',
          caroClause: 'CARO 2020 Clause 3(ii)(b)',
          deliverable: 'Quarterly Stock vs Bank Return Variance Schedule',
          objective: 'Auditing quarterly stock and book-debt statements submitted to banks for sanctioned working-capital limits (> ₹5 Cr) against accounting ledgers, reporting all differences.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '5. Capital Work-in-Progress (CWIP) & Impairment',
          section: 'Section 143(3)',
          mandatoryRules: 'Schedule III (Division I & II); Ind AS 36 / AS 28 (Impairment)',
          caroClause: 'CARO 2020 Clause 3(i)(e)',
          deliverable: 'CWIP / Intangible Aging Schedule (<1, 1-2, 2-3, >3 yrs)',
          objective: 'Scrutinizing suspended capital projects, cost overruns against original approved budgets, completion timelines, and testing for asset impairment losses.',
        ),
      ],
    ),

    // Module 3: Corporate Liabilities, Solvency & Liquidity Assurance
    _StatutoryAuditModule(
      title: 'Module 3: Corporate Liabilities, Solvency & Liquidity Assurance',
      description: 'Focuses on verifying third-party debt covenants, public deposits, financial solvency risks, and statutory remittances.',
      subTracks: [
        _StatutoryAuditSubTrack(
          subTrack: '1. Public Deposit & Unsecured Loan Controls',
          section: 'Sections 73, 74, 75, 76',
          mandatoryRules: 'Companies (Acceptance of Deposits) Rules, 2014; RBI Act NBFC Rules',
          caroClause: 'CARO 2020 Clause 3(v)',
          deliverable: 'Form DPT-3 Audit Review Copy',
          objective: 'Verifying compliance with credit-rating mandates, deposit repayment reserves, and confirming deemed deposits from directors/shareholders follow statutory limits.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '2. Debt Repayment Defaults & Wilful Defaulter Scrutiny',
          section: 'Section 143(1)',
          mandatoryRules: 'RBI Master Circular on Wilful Defaulters; Companies Act Sec 180',
          caroClause: 'CARO 2020 Clause 3(ix)(a), 3(ix)(b)',
          deliverable: 'Lender-Wise Default & Restructuring Table',
          objective: 'Auditing defaults in repayment of principal and interest to banks, financial institutions, or debenture holders, and verifying if the company was declared a Wilful Defaulter.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '3. Fund Diversion & Short-Term Loan Utilization',
          section: 'Section 143(1)(a)',
          mandatoryRules: 'ICAI Guidance Note on Audit of Borrowings; RBI End-Use Guidelines',
          caroClause: 'CARO 2020 Clause 3(ix)(c), 3(ix)(d), 3(ix)(e)',
          deliverable: 'End-Use of Borrowings Verification Report',
          objective: 'Proving term loans were utilized solely for sanctioned purposes and verifying that short-term loans were not funneled into long-term capital investments or subsidiary financing.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '4. Undisputed & Litigated Statutory Dues',
          section: 'Section 143(3)',
          mandatoryRules: "Employees' PF Act, ESI Act, CGST Act, Income Tax Act",
          caroClause: 'CARO 2020 Clause 3(vii)(a), 3(vii)(b)',
          deliverable: 'Statutory Dues Outstanding (>6 Months) Schedule',
          objective: 'Compiling undisputed statutory liabilities unpaid for more than 6 months from due date, along with disputed statutory demands pending before appellate authorities (CIT(A), ITAT, High Court).',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '5. Going Concern & 12-Month Solvency Assessment',
          section: 'Section 134(5)',
          mandatoryRules: 'ICAI SA 570 (Revised) Going Concern; Schedule III Financial Ratios',
          caroClause: 'CARO 2020 Clause 3(xix)',
          deliverable: '12-Month Solvency Assessment Memo (SA 570)',
          objective: 'Evaluating financial ratios (Current, Debt-Equity, Debt Service Coverage), asset-liability realization schedules, and board plans to confirm operational capability for the next 12 months.',
        ),
      ],
    ),

    // Module 4: Related Parties, Corporate Capital & Statutory Fraud
    _StatutoryAuditModule(
      title: 'Module 4: Related Parties, Corporate Capital & Statutory Fraud',
      description: 'Focuses on detecting capital misallocations, director loans, undisclosed income, preferential issues, and white-collar fraud investigations.',
      subTracks: [
        _StatutoryAuditSubTrack(
          subTrack: '1. Preferential Issue & Private Placement Scrutiny',
          section: 'Section 42, Section 62',
          mandatoryRules: 'Companies (Prospectus & Allotment of Securities) Rules, 2014',
          caroClause: 'CARO 2020 Clause 3(x)(a), 3(x)(b)',
          deliverable: 'Form PAS-3 / PAS-4 Compliance Review Memo',
          objective: 'Confirming equity/convertible funds raised via private placement complied with Section 42/62 rules and proceeds were used strictly for stated prospectus objectives.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '2. Director Loans & Cross-Entity Investments',
          section: 'Section 185, Section 186',
          mandatoryRules: 'Companies (Meetings of Board & its Powers) Rules, 2014',
          caroClause: 'CARO 2020 Clause 3(iv), Clause 3(iii)',
          deliverable: 'Sec 185 / 186 Loan & Guarantee Register (Form MBP-2)',
          objective: 'Auditing director loans, inter-corporate deposits, guarantees, and securities to ensure they fall within the 60% paid-up capital or 100% free reserves ceiling limits.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '3. Related Party Contract Approvals',
          section: 'Section 177, Section 188',
          mandatoryRules: 'Rule 15 of Companies (Meetings of Board) Rules; Ind AS 24 / AS 18',
          caroClause: 'CARO 2020 Clause 3(xiii)',
          deliverable: 'Form AOC-2 Compliance Verification Schedule',
          objective: "Verifying Audit Committee omnibus approvals, Board/Shareholder resolutions, arm's length pricing evidence, and related-party disclosure completeness.",
        ),
        _StatutoryAuditSubTrack(
          subTrack: '4. Undisclosed Income & Search Surrenders',
          section: 'Section 143(3)',
          mandatoryRules: 'Income Tax Act, 1961 (Search u/s 132 / Survey u/s 133A)',
          caroClause: 'CARO 2020 Clause 3(viii)',
          deliverable: 'Tax Surrendered Income Reconciliation Note',
          objective: 'Confirming that undisclosed or unrecorded income surrendered during income-tax search/survey assessments has been recorded in the books of accounts during the year.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '5. Statutory Fraud Detection & MCA Reporting',
          section: 'Section 143(12), Section 447',
          mandatoryRules: 'Rule 13 of Companies (Audit & Auditors) Rules, 2014; ICAI SA 240',
          caroClause: 'CARO 2020 Clause 3(xi)(a), 3(xi)(b), 3(xi)(c)',
          deliverable: 'Form ADT-4 (Whistleblower & Fraud Dossier to MCA)',
          objective: 'Investigating frauds by/on the company, evaluating whistleblower grievances, and executing mandatory reporting of frauds (≥ ₹1 Cr) to the Central Government within 60 days.',
        ),
      ],
    ),

    // Module 5: Audit Opinion, Regulatory Closures & Archival
    _StatutoryAuditModule(
      title: 'Module 5: Audit Opinion, Regulatory Closures & Archival',
      description: 'Focuses on final financial reporting, Internal Financial Controls (IFC) certification, CSR audit compliance, audit opinion formation, and tamper-proof archival.',
      subTracks: [
        _StatutoryAuditSubTrack(
          subTrack: '1. Internal Financial Controls over Reporting (ICFR)',
          section: 'Section 143(3)(i)',
          mandatoryRules: 'ICAI Guidance Note on Audit of Internal Financial Controls',
          caroClause: "Annexure to Independent Auditor's Report (IFC Opinion)",
          deliverable: 'IFC Adequacy & Operating Effectiveness Report',
          objective: 'Testing design and operational effectiveness of enterprise IT general controls, financial authorization workflows, and segregation of duties (SoD).',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '2. Corporate Social Responsibility (CSR) Audit',
          section: 'Section 135',
          mandatoryRules: 'Companies (CSR Policy) Rules, 2014; ICAI Technical Guidance Note',
          caroClause: 'CARO 2020 Clause 3(xx)(a), 3(xx)(b)',
          deliverable: 'Form CSR-1 / CSR-2 Working Paper Schedule',
          objective: 'Verifying calculation of 2% average net profits under Section 198, tracking unspent ongoing project funds transferred to Section 135(6) accounts within 30 days.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '3. Management Representations & Subsequent Events',
          section: 'Section 143(2)',
          mandatoryRules: 'ICAI SA 580 (Written Representations); ICAI SA 560 (Subsequent Events)',
          caroClause: 'General Substantive Review Procedures',
          deliverable: 'Signed Management Representation Letter (MRL)',
          objective: 'Obtaining written management attestations regarding full record disclosure, absence of unrecorded liabilities, and reviewing material financial events occurring after balance sheet date.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: "4. Independent Auditor's Report Formulation",
          section: 'Section 143(2), Section 143(3)',
          mandatoryRules: 'ICAI SA 700 (Unmodified), SA 705 (Modifications), SA 706 (Emphasis of Matter)',
          caroClause: 'Full Statutory Audit Sign-off',
          deliverable: 'Independent Auditor’s Report + Full CARO Annexure',
          objective: 'Drafting the formal audit opinion (Unqualified, Qualified, Adverse, or Disclaimer of Opinion) covering True & Fair view, Rule 11 statutory clauses, and CARO disclosures.',
        ),
        _StatutoryAuditSubTrack(
          subTrack: '5. Digital Identity Attestation & 7-Year Lock',
          section: 'Section 128(5)',
          mandatoryRules: 'Gazette No. 1-CA(7)/192/2019; ICAI Peer Review Board Rules',
          caroClause: 'ICAI Mandatory Document Tracking',
          deliverable: 'UDIN Registration Certificate + Sealed Archival Hash',
          objective: 'Generating the mandatory 18-digit Unique Document Identification Number (UDIN) on the ICAI portal, locking the audit file, and enforcing the statutory 7-year retention rule under Section 128(5).',
        ),
      ],
    ),
  ];

  // ─── STATUTORY FINANCIAL AUDIT MODULES (COMPANIES ACT 2013 & CARO 2020) ───
  Widget _buildStatutoryAuditModuleView(_StatutoryAuditModule module, bool isMobile, int moduleIndex) {
    final isMacOS = AppColors.isDesktopPlatform(context);
    final isCompact = !isMacOS && isMobile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Module Header Banner matching image style
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F7FF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFD0E1FD)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                module.title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                module.description,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF475569),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Verification Matrix Table
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: 1280,
              child: Column(
                children: [
                  // Table Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFFFFF),
                      border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                    ),
                    child: const Row(
                      children: [
                        SizedBox(
                          width: 200,
                          child: Text(
                            'SUB-TRACK',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 160,
                          child: Text(
                            'SECTION (COMPANIES ACT, 2013)',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 220,
                          child: Text(
                            'MANDATORY RULES & STANDARDS',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 180,
                          child: Text(
                            'CARO 2020 / AUDIT CLAUSE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 180,
                          child: Text(
                            'STATUTORY DELIVERABLE / FORM',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'CORE AUDIT VERIFICATION OBJECTIVE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Table Rows
                  ...module.subTracks.asMap().entries.map((entry) {
                    final index = entry.key;
                    final item = entry.value;
                    final isLast = index == module.subTracks.length - 1;

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: isLast
                            ? null
                            : const Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Sub-track
                          SizedBox(
                            width: 200,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                item.subTrack,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                          // 2. Section
                          SizedBox(
                            width: 160,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                item.section,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF2563EB),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                          // 3. Mandatory Rules
                          SizedBox(
                            width: 220,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                item.mandatoryRules,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF475569),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                          // 4. CARO Clause
                          SizedBox(
                            width: 180,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                item.caroClause,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                          // 5. Deliverable
                          SizedBox(
                            width: 180,
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFBBF7D0)),
                                ),
                                child: Text(
                                  item.deliverable,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF166534),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // 6. Objective
                          Expanded(
                            child: Text(
                              item.objective,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF334155),
                                height: 1.45,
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
          ),
        ),

        const SizedBox(height: 18),

        // Quick Navigation Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: isCompact
              ? Column(
                  children: [
                    Text(
                      'Module ${moduleIndex + 1} of ${_statutoryAuditModules.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              setState(() {
                                if (moduleIndex > 0) {
                                  _activeSubTab = 4 + moduleIndex - 1;
                                } else {
                                  _activeSubTab = 3; // Direct Bank BRS Engine
                                }
                              });
                            },
                            icon: const Icon(LucideIcons.arrowLeft, size: 14),
                            label: Text(
                              moduleIndex > 0 ? 'Prev: Mod $moduleIndex' : 'Prev: BRS Engine',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF334155),
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (moduleIndex < _statutoryAuditModules.length - 1)
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                setState(() {
                                  _activeSubTab = 4 + moduleIndex + 1;
                                });
                              },
                              icon: const Icon(LucideIcons.arrowRight, size: 14),
                              label: Text(
                                'Next: Mod ${moduleIndex + 2}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2563EB),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                elevation: 0,
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFF86EFAC)),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(LucideIcons.checkCheck, size: 13, color: Color(0xFF166534)),
                                  SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'All Modules Ready',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF166534),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          if (moduleIndex > 0) {
                            _activeSubTab = 4 + moduleIndex - 1;
                          } else {
                            _activeSubTab = 3; // Direct Bank BRS Engine
                          }
                        });
                      },
                      icon: const Icon(LucideIcons.arrowLeft, size: 14),
                      label: Text(
                        moduleIndex > 0
                            ? 'Previous: Module $moduleIndex'
                            : 'Previous: Direct Bank BRS',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF334155),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        backgroundColor: Colors.white,
                      ),
                    ),
                    Text(
                      'Module ${moduleIndex + 1} of ${_statutoryAuditModules.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    if (moduleIndex < _statutoryAuditModules.length - 1)
                      ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            _activeSubTab = 4 + moduleIndex + 1;
                          });
                        },
                        icon: const Icon(LucideIcons.arrowRight, size: 14),
                        label: Text(
                          'Next: Module ${moduleIndex + 2}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF86EFAC)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.checkCheck, size: 14, color: Color(0xFF166534)),
                            SizedBox(width: 6),
                            Text(
                              'All 5 Modules Ready',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF166534),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  // ─── TAX AUDIT MODULE DATA STRUCTURES (SEC 44AB & FORM 3CD) ───
  static const List<_TaxAuditModule> _taxAuditModules = [
    // Module 1: Applicability, Accounting Policies & Profit Adjustments
    _TaxAuditModule(
      title: 'Module 1: Applicability, Accounting Policies & Profit Adjustments',
      description: 'Audits tax thresholds, books of account eligibility, compliance with the Income Computation and Disclosure Standards (ICDS), and conversions of capital assets into stock.',
      subTracks: [
        _TaxAuditSubTrack(
          subTrack: '1. Thresholds & Presumptive Exclusions',
          actSection: 'Section 44AB, Section 44AD, Section 44ADA',
          rules: 'Rule 6G(1)(a)/(b)',
          form3cdClause: 'Clauses 1 to 8, Clause 12',
          deliverable: 'Form 3CA / Form 3CB Audit Report',
          objective: 'Verifying whether turnover exceeds ₹1 Cr (or ₹10 Cr if cash transactions \u2264 5%) and evaluating opt-outs from presumptive schemes.',
        ),
        _TaxAuditSubTrack(
          subTrack: '2. Books of Accounts & Storage Location',
          actSection: 'Section 44AA',
          rules: 'Rule 6F',
          form3cdClause: 'Clause 11(a)-(c)',
          deliverable: 'Books of Account Examination Sheet',
          objective: 'Auditing the list of books maintained (Cash Book, Journal, Ledgers), whether computer-generated or manual, and physical storage addresses.',
        ),
        _TaxAuditSubTrack(
          subTrack: '3. Method of Accounting & ICDS Deviations',
          actSection: 'Section 145, Section 145A',
          rules: 'Rule 144; Notification No. S.O. 3079(E)',
          form3cdClause: 'Clause 13(a)-(f)',
          deliverable: 'ICDS I to X Reconciliation Schedule',
          objective: 'Scrutinizing mercantile vs. cash methods, valuation adjustments for tax (inclusive of taxes under Sec 145A), and deviations from 10 ICDS standards.',
        ),
        _TaxAuditSubTrack(
          subTrack: '4. Stock Valuation & Inventory Deviations',
          actSection: 'Section 145A',
          rules: 'Rule 115; ICDS II (Valuation of Inventories)',
          form3cdClause: 'Clause 14(a)-(b)',
          deliverable: 'Closing Stock Valuation Variance Matrix',
          objective: 'Reporting methods used for valuing finished goods/raw materials and quantifying deviations from cost or net realizable value (NRV).',
        ),
        _TaxAuditSubTrack(
          subTrack: '5. Capital Asset Conversion into Stock',
          actSection: 'Section 45(2)',
          rules: 'Rule 8',
          form3cdClause: 'Clause 15',
          deliverable: 'Capital Conversion & Fair Value Schedule',
          objective: 'Tracking fixed/capital assets converted into stock-in-trade, recording dates of acquisition, cost, and fair market value (FMV) on date of conversion.',
        ),
      ],
    ),

    // Module 2: Statutory Business Disallowances & Cash Watchdogs
    _TaxAuditModule(
      title: 'Module 2: Statutory Business Disallowances & Cash Watchdogs',
      description: 'Focuses on identifying illegal, non-business, or restricted expenses that must be added back to P&L to determine correct taxable business income.',
      subTracks: [
        _TaxAuditSubTrack(
          subTrack: '1. Cash Expenditure Watchdog',
          actSection: 'Section 40A(3), Section 40A(3A)',
          rules: 'Rule 6DD',
          form3cdClause: 'Clause 21(d)(A) & (B)',
          deliverable: 'Sec 40A(3) Disallowance Ledger',
          objective: 'Aggregating payments exceeding ₹10,000/day (or ₹35,000 for transporters) made in cash and verifying genuine exemptions under Rule 6DD.',
        ),
        _TaxAuditSubTrack(
          subTrack: '2. Withholding Tax Non-Compliance Disallowance',
          actSection: 'Section 40(a)(ia), Section 40(a)(i)',
          rules: 'Rule 30, Rule 31A',
          form3cdClause: 'Clause 21(b)',
          deliverable: '30% Expenditure Disallowance Statement',
          objective: 'Flagging 30% disallowance on resident vendor payments and 100% on non-resident payments where TDS was not deducted or deposited late.',
        ),
        _TaxAuditSubTrack(
          subTrack: '3. Personal Expenses, Fines & Political Donations',
          actSection: 'Section 37(1), Section 40(a)(iib)',
          rules: 'Explanation 1, 2, 3 to Sec 37(1)',
          form3cdClause: 'Clause 21(a)',
          deliverable: 'Non-Business & Penal Expenses Matrix',
          objective: 'Adding back personal expenses, statutory fines/penalties for law violations, CSR expenditures, and corporate political advertisements.',
        ),
        _TaxAuditSubTrack(
          subTrack: '4. Related Party Payments (Excessive / Unreasonable)',
          actSection: 'Section 40A(2)(b)',
          rules: '—',
          form3cdClause: 'Clause 23',
          deliverable: 'Related Party Payment Scrutiny Note',
          objective: 'Evaluating whether payments for goods/services made to directors, relatives, or substantial interest holders exceed prevailing open-market value.',
        ),
        _TaxAuditSubTrack(
          subTrack: '5. Deemed Income & Prior Period Items',
          actSection: 'Section 41(1), Section 145',
          rules: '—',
          form3cdClause: 'Clause 24, Clause 27(b)',
          deliverable: 'Trading Liability Remission & Prior Item List',
          objective: 'Auditing remission/cessation of expired creditor liabilities and listing debits/credits pertaining to previous financial years.',
        ),
      ],
    ),

    // Module 3: MSME Protections, Deductions on Actual Payment & Statutory Dues
    _TaxAuditModule(
      title: 'Module 3: MSME Protections, Deductions on Actual Payment & Statutory Dues',
      description: 'Audits expenses allowable only on actual discharge, delayed vendor settlements under the MSMED Act, and employee benefit remittances.',
      subTracks: [
        _TaxAuditSubTrack(
          subTrack: '1. MSME Timely Payment Enforcement',
          actSection: 'Section 43B(h)',
          rules: 'Section 15 & 16 of MSMED Act, 2006',
          form3cdClause: 'Clause 22, Clause 26',
          deliverable: 'MSME Overdue (>15/45 Days) Disallowance Tracker',
          objective: 'Tracking invoices from Micro/Small enterprises unpaid within 15 days (or 45 days under contract) to disallow the deduction until actual payment.',
        ),
        _TaxAuditSubTrack(
          subTrack: '2. Deductions on Actual Payment Basis',
          actSection: 'Section 43B(a)-(g)',
          rules: '—',
          form3cdClause: 'Clause 26',
          deliverable: 'Sec 43B Payment Verification Ledger',
          objective: 'Verifying whether taxes, duties, cess, employee bonus, and bank loan interest were actually paid on or before the ITR filing due date.',
        ),
        _TaxAuditSubTrack(
          subTrack: '3. Employee Welfare Funds (PF / ESI) Timing',
          actSection: 'Section 36(1)(va), Section 2(24)(x)',
          rules: "Employees' Provident Fund & ESI Schemes",
          form3cdClause: 'Clause 20(b)',
          deliverable: 'Statutory Dues Clock (PF/ESI Deposit Table)',
          objective: 'Auditing employee salary deductions for PF/ESI and flagging permanent disallowances if deposited even one day past the statutory monthly due date.',
        ),
        _TaxAuditSubTrack(
          subTrack: '4. Tax Depreciation & Asset Blocks',
          actSection: 'Section 32, Section 50',
          rules: 'Rule 5',
          form3cdClause: 'Clause 18(a)-(e)',
          deliverable: 'Form 3CD Depreciation Schedule',
          objective: 'Computing block-wise depreciation, testing the < 180-day half-rate rule on additions, and determining short-term capital gains on block wipeouts.',
        ),
        _TaxAuditSubTrack(
          subTrack: '5. Special Deductions & Scientific Research',
          actSection: 'Section 33AB, 35, 35D',
          rules: 'Rule 5C, 5D, 6',
          form3cdClause: 'Clause 19',
          deliverable: 'Amortization of Preliminary Expenses Sheet',
          objective: 'Verifying amounts debited to P&L for scientific research, telecommunication licenses, or 1/5th amortizations of preliminary company incorporation expenses.',
        ),
      ],
    ),

    // Module 4: Withholding Taxes, GST Expense Split & Cash Loans
    _TaxAuditModule(
      title: 'Module 4: Withholding Taxes, GST Expense Split & Cash Loans',
      description: 'Audits end-to-end TDS/TCS liabilities, the comprehensive GST expense breakdown under Clause 44, and unaccounted loan acceptances/repayments.',
      subTracks: [
        _TaxAuditSubTrack(
          subTrack: '1. TDS / TCS Master Compliance Verification',
          actSection: 'Chapter XVII-B (Sec 192 to 195, 194Q, 206C)',
          rules: 'Rule 30, Rule 31A',
          form3cdClause: 'Clause 34(a), (b), (c)',
          deliverable: 'Clause 34 Master Schedule (.XLSX)',
          objective: 'Reconciling expense accounts against TAN returns (Form 24Q, 26Q), tracing short-deductions, non-deductions, and late-deposit interest under Sec 201(1A).',
        ),
        _TaxAuditSubTrack(
          subTrack: '2. Clause 44 GST Expense Breakdown',
          actSection: 'Section 44AB read with CGST Act, 2017',
          rules: 'Circular No. 10/2022; ICAI Tax Audit Guidance',
          form3cdClause: 'Clause 44',
          deliverable: 'Clause 44 Expenditure Bifurcation Matrix',
          objective: 'Splitting total annual expenditure between registered entities (exempt, composition, standard) and unregistered suppliers.',
        ),
        _TaxAuditSubTrack(
          subTrack: '3. Unaccounted Cash Loans & Deposits',
          actSection: 'Section 269SS, Section 269ST',
          rules: 'Rule 47',
          form3cdClause: 'Clause 31(a)-(bb)',
          deliverable: 'Sec 269SS/ST Cash Receipt Register',
          objective: 'Scrutinizing loans, deposits, or transaction settlements exceeding ₹20,000 taken or accepted otherwise than by account-payee cheque/bank transfer.',
        ),
        _TaxAuditSubTrack(
          subTrack: '4. Cash Loan Repayments & Advances',
          actSection: 'Section 269T',
          rules: 'Rule 47',
          form3cdClause: 'Clause 31(c)-(e)',
          deliverable: 'Sec 269T Repayment Ledger',
          objective: 'Auditing repayment of loans, deposits, or advances exceeding ₹20,000 to verify that funds were returned strictly through verified banking channels.',
        ),
        _TaxAuditSubTrack(
          subTrack: '5. Dividend & Foreign Receipts',
          actSection: 'Section 115BBDA, Section 285A',
          rules: 'Rule 114DA',
          form3cdClause: 'Clause 36, Clause 41',
          deliverable: 'Dividend & International Transaction Memo',
          objective: 'Disclosing distributed dividends, tax deductions under Sec 194, and evaluating reporting on outbound remittances (Form 15CA/CB).',
        ),
      ],
    ),

    // Module 5: Ratios, Tax Credits, Losses & e-Filing Closures
    _TaxAuditModule(
      title: 'Module 5: Ratios, Tax Credits, Losses & e-Filing Closures',
      description: 'Validates analytical balance sheet ratios, tax-loss adjustments, deduction claims under Chapter VI-A, and final digital XML/JSON submission.',
      subTracks: [
        _TaxAuditSubTrack(
          subTrack: '1. Business Financial Ratio Analysis',
          actSection: 'Section 44AB',
          rules: 'ICAI Guidance Note on Tax Audit',
          form3cdClause: 'Clause 40',
          deliverable: 'Comparative Financial Ratio Statement',
          objective: 'Computing Gross Profit/Turnover, Net Profit/Turnover, Stock-in-Trade Turnover, and Material Consumed ratios compared against the previous financial year.',
        ),
        _TaxAuditSubTrack(
          subTrack: '2. Brought-Forward Losses & Depreciation',
          actSection: 'Section 72, Section 73, Section 79',
          rules: '—',
          form3cdClause: 'Clause 32(a)-(e)',
          deliverable: 'Loss Set-off & Carry-Forward Matrix',
          objective: 'Auditing availability of business/speculation losses and checking change in shareholding (> 51%) under Section 79 to restrict loss carry-forward.',
        ),
        _TaxAuditSubTrack(
          subTrack: '3. Deductions under Chapter VI-A & 10AA',
          actSection: 'Section 80-IA, 80-IB, 80-IC, 80JJAA',
          rules: 'Rule 18BBB, 19AB',
          form3cdClause: 'Clause 33',
          deliverable: 'Chapter VI-A Statutory Eligibility Memo',
          objective: 'Certifying claims for profits from industrial undertakings, SEZ units (Sec 10AA), and new employee generation benefits under Section 80JJAA.',
        ),
        _TaxAuditSubTrack(
          subTrack: '4. Minimum Alternate Tax (MAT) Scrutiny',
          actSection: 'Section 115JB',
          rules: 'Rule 40B; Form 29B',
          form3cdClause: 'Clause 37 (General Reporting)',
          deliverable: 'Book Profit & MAT Working Sheet',
          objective: 'Auditing book profit calculations, adjustments for non-taxable reserves, and generating certified Form 29B for corporate clients.',
        ),
        _TaxAuditSubTrack(
          subTrack: '5. Tax Audit Final Sign-Off & e-Portal Filing',
          actSection: 'Section 288 (Authorized Representative)',
          rules: 'Rule 131; Notification No. 1/2021',
          form3cdClause: 'Final Sign-Off',
          deliverable: '1-Click Form 3CD JSON/XML + UDIN Certificate',
          objective: 'Compiling the complete 44-clause dataset into the official Income Tax e-filing JSON schema, validating hashes, and generating the mandatory UDIN.',
        ),
      ],
    ),
  ];

  // ─── TAX AUDIT MODULES (SECTION 44AB & FORM 3CD) ───
  Widget _buildTaxAuditModuleView(_TaxAuditModule module, bool isMobile, int moduleIndex) {
    final isMacOS = AppColors.isDesktopPlatform(context);
    final isCompact = !isMacOS && isMobile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Module Header Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFFFCD34D)),
                      ),
                      child: Text(
                        'SEC 44AB • FORM 3CD MODULE ${moduleIndex + 1}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB45309),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(LucideIcons.fileSpreadsheet, size: 16, color: Color(0xFFB45309)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                module.title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                module.description,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF475569),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Verification Matrix Table
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: 1280,
              child: Column(
                children: [
                  // Table Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFFFFF),
                      border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                    ),
                    child: const Row(
                      children: [
                        SizedBox(
                          width: 200,
                          child: Text(
                            'SUB-TRACK',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 170,
                          child: Text(
                            'INCOME TAX ACT, 1961',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 210,
                          child: Text(
                            'INCOME TAX RULES, 1962',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 170,
                          child: Text(
                            'FORM 3CD CLAUSE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 190,
                          child: Text(
                            'STATUTORY DELIVERABLE / SCHEDULE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'CORE AUDIT VERIFICATION OBJECTIVE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Table Rows
                  ...module.subTracks.asMap().entries.map((entry) {
                    final index = entry.key;
                    final item = entry.value;
                    final isLast = index == module.subTracks.length - 1;

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: isLast
                            ? null
                            : const Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Sub-track
                          SizedBox(
                            width: 200,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                item.subTrack,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                          // 2. Income Tax Act
                          SizedBox(
                            width: 170,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                item.actSection,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFD97706),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                          // 3. Income Tax Rules
                          SizedBox(
                            width: 210,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                item.rules,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF475569),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                          // 4. Form 3CD Clause
                          SizedBox(
                            width: 170,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                item.form3cdClause,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                          // 5. Deliverable
                          SizedBox(
                            width: 190,
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFFDE68A)),
                                ),
                                child: Text(
                                  item.deliverable,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFB45309),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // 6. Objective
                          Expanded(
                            child: Text(
                              item.objective,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF334155),
                                height: 1.45,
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
          ),
        ),

        const SizedBox(height: 18),

        // Quick Navigation Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: isCompact
              ? Column(
                  children: [
                    Text(
                      'Module ${moduleIndex + 1} of ${_taxAuditModules.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              setState(() {
                                if (moduleIndex > 0) {
                                  _activeSubTab = 5 + moduleIndex - 1;
                                } else {
                                  _activeSubTab = 4; // Statutory Dues Clock (PF/ESI)
                                }
                              });
                            },
                            icon: const Icon(LucideIcons.arrowLeft, size: 14),
                            label: Text(
                              moduleIndex > 0 ? 'Prev: Mod $moduleIndex' : 'Prev: Dues Clock',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF334155),
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (moduleIndex < _taxAuditModules.length - 1)
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                setState(() {
                                  _activeSubTab = 5 + moduleIndex + 1;
                                });
                              },
                              icon: const Icon(LucideIcons.arrowRight, size: 14),
                              label: Text(
                                'Next: Mod ${moduleIndex + 2}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFD97706),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                elevation: 0,
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFFCD34D)),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(LucideIcons.checkCheck, size: 13, color: Color(0xFFB45309)),
                                  SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'All Modules Ready',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          if (moduleIndex > 0) {
                            _activeSubTab = 5 + moduleIndex - 1;
                          } else {
                            _activeSubTab = 4; // Statutory Dues Clock (PF/ESI)
                          }
                        });
                      },
                      icon: const Icon(LucideIcons.arrowLeft, size: 14),
                      label: Text(
                        moduleIndex > 0
                            ? 'Previous: Module $moduleIndex'
                            : 'Previous: Statutory Dues Clock',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF334155),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        backgroundColor: Colors.white,
                      ),
                    ),
                    Text(
                      'Module ${moduleIndex + 1} of ${_taxAuditModules.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    if (moduleIndex < _taxAuditModules.length - 1)
                      ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            _activeSubTab = 5 + moduleIndex + 1;
                          });
                        },
                        icon: const Icon(LucideIcons.arrowRight, size: 14),
                        label: Text(
                          'Next: Module ${moduleIndex + 2}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD97706),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFCD34D)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.checkCheck, size: 14, color: Color(0xFFB45309)),
                            SizedBox(width: 6),
                            Text(
                              'All 5 Modules Ready',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  // ─── GENERAL SUITE CONTENT FOR OTHER AUDITOR ROLES ───
  Widget _buildGeneralAuditorSuiteContent(bool isMobile) {
    final subTabs = _getSuiteSubTabs();
    final currentSubTab = _activeSubTab < subTabs.length ? subTabs[_activeSubTab] : subTabs[0];
    final isMacOS = AppColors.isDesktopPlatform(context);
    final isCompact = !isMacOS && isMobile;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCompact) ...[
            Row(
              children: [
                const Icon(LucideIcons.clipboardCheck, size: 16, color: Color(0xFF166534)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    currentSubTab,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Automated compliance, verification checks and working papers for ${_getAuditorRoleDisplayName(_selectedAuditorIndex)}.',
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: InkWell(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Generating $currentSubTab Report...'),
                      backgroundColor: const Color(0xFF166534),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF166534),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.download, size: 14, color: Colors.white),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '1-Click Export (.PDF)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(LucideIcons.clipboardCheck, size: 16, color: Color(0xFF166534)),
                          const SizedBox(width: 8),
                          Text(
                            currentSubTab,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Automated compliance, verification checks and working papers for ${_getAuditorRoleDisplayName(_selectedAuditorIndex)}.',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                InkWell(
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Generating $currentSubTab Report...'),
                        backgroundColor: const Color(0xFF166534),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF166534),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.download, size: 14, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          '1-Click Export (.PDF)',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isCompact) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'STATUS: COMPLIANT & READY FOR SIGNING',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('UDIN COMPLIANT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                      ),
                    ],
                  ),
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'STATUS: COMPLIANT & READY FOR SIGNING',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('UDIN COMPLIANT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  '• Verified data feeds from company trial balance and statutory ledgers.\n'
                  '• Checklists updated to the latest Ministry of Corporate Affairs (MCA) and technical standards.\n'
                  '• Ready for peer review packaging and partner digital certificate attachment.',
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700, height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── SUITE METADATA HELPERS ───
  String _getSuiteTitle() {
    switch (_selectedAuditorIndex) {
      case 0:
        return 'Statutory Financial Audit Suite';
      case 1:
        return 'Tax Audit & Form 3CD Hub';
      default:
        final archived = getArchivedAuditorRole(_selectedAuditorIndex);
        if (archived != null) return archived.suiteTitle;
        return 'Statutory Financial Audit Suite';
    }
  }

  String _getSuiteBadge() {
    switch (_selectedAuditorIndex) {
      case 0:
        return 'ICAI CA STANDARD';
      case 1:
        return 'SEC 44AB TAX AUDIT';
      default:
        final archived = getArchivedAuditorRole(_selectedAuditorIndex);
        if (archived != null) return archived.suiteBadge;
        return 'ICAI CA STANDARD';
    }
  }

  String _getSuiteSubtitle() {
    switch (_selectedAuditorIndex) {
      case 0:
        return "Prove a 'true and fair view' under Section 143 of the Companies Act and Indian Accounting Standards (Ind AS).";
      case 1:
        return 'Verify compliance under Section 44AB and auto-populate Form 3CD.';
      default:
        final archived = getArchivedAuditorRole(_selectedAuditorIndex);
        if (archived != null) return archived.suiteSubtitle;
        return "Prove a 'true and fair view' under Section 143 of the Companies Act and Indian Accounting Standards (Ind AS).";
    }
  }

  String _getCoreDeliverableText() {
    switch (_selectedAuditorIndex) {
      case 0:
        return 'Rule 11(g) Audit Trail Certificate & SA 230 Working Paper Bundle';
      case 1:
        return '1-Click Form 3CD Data Extractor (Clauses 21, 34, 44, Sec 43B(h))';
      default:
        final archived = getArchivedAuditorRole(_selectedAuditorIndex);
        if (archived != null) return archived.coreDeliverableText;
        return 'Rule 11(g) Audit Trail Certificate & SA 230 Working Paper Bundle';
    }
  }

  List<String> _getSuiteSubTabs() {
    switch (_selectedAuditorIndex) {
      case 0:
        return [
          'Rule 11(g) Vault & Certificate',
          'Smart Vouching & Sampler',
          'Fixed Asset & Depreciation',
          'Direct Bank BRS Engine',
          'Corporate Governance, Appointment & Pre-Audit Controls',
          'Substantive Asset Verification & Title Due Diligence',
          'Corporate Liabilities, Solvency & Liquidity Assurance',
          'Related Parties, Corporate Capital & Statutory Fraud',
          'Audit Opinion, Regulatory Closures & Archival',
        ];
      case 1:
        return [
          'Rule 11(g) Vault & Certificate',
          'Smart Vouching & Sampler',
          'Fixed Asset & Depreciation',
          'Direct Bank BRS Engine',
        ];
      default:
        final archived = getArchivedAuditorRole(_selectedAuditorIndex);
        if (archived != null) return archived.subTabs;
        return [
          'Rule 11(g) Vault & Certificate',
          'Smart Vouching & Sampler',
          'Fixed Asset & Depreciation',
          'Direct Bank BRS Engine',
        ];
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // ADVISORY TOP TABS BAR (Matches Reference Image)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildAdvisoryTabsBar(bool isMobile) {
    final items = <({String label, IconData icon, bool selected, VoidCallback onTap})>[
      (
        label: 'Home',
        icon: LucideIcons.home,
        selected: _activeAdvisoryTab == 0,
        onTap: () => setState(() {
          _activeAdvisoryTab = 0;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Clients',
        icon: LucideIcons.users,
        selected: _activeAdvisoryTab == 1 && !_showClientRequests,
        onTap: () => setState(() {
          _activeAdvisoryTab = 1;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Client Requests',
        icon: LucideIcons.mail,
        selected: _activeAdvisoryTab == 1 && _showClientRequests,
        onTap: () => setState(() {
          _activeAdvisoryTab = 1;
          _showTeamRequests = false;
          _showClientRequests = true;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Tasks',
        icon: LucideIcons.checkSquare,
        selected: _activeAdvisoryTab == 2,
        onTap: () => setState(() {
          _activeAdvisoryTab = 2;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Teams',
        icon: LucideIcons.users,
        selected: _activeAdvisoryTab == 3,
        onTap: () => setState(() {
          _activeAdvisoryTab = 3;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Time Tracking',
        icon: LucideIcons.clock,
        selected: _activeAdvisoryTab == 4,
        onTap: () => setState(() {
          _activeAdvisoryTab = 4;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Workpaper',
        icon: LucideIcons.fileText,
        selected: _activeAdvisoryTab == 5,
        onTap: () => setState(() {
          _activeAdvisoryTab = 5;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Smart Vouching & Sampler',
        icon: LucideIcons.search,
        selected: _activeAdvisoryTab == 6 && _activeSubTab == 1,
        onTap: () => setState(() {
          _activeAdvisoryTab = 6;
          _activeSubTab = 1;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Fixed Asset & Depreciation',
        icon: LucideIcons.building,
        selected: _activeAdvisoryTab == 6 && _activeSubTab == 2,
        onTap: () => setState(() {
          _activeAdvisoryTab = 6;
          _activeSubTab = 2;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Direct Bank BRS Engine',
        icon: LucideIcons.landmark,
        selected: _activeAdvisoryTab == 6 && _activeSubTab == 3,
        onTap: () => setState(() {
          _activeAdvisoryTab = 6;
          _activeSubTab = 3;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      if (_selectedAuditorIndex != 1)
        (
          label: 'Rule Book',
          icon: LucideIcons.bookOpen,
          selected: _activeAdvisoryTab == 6 && _activeSubTab >= 4,
          onTap: () => setState(() {
            _activeAdvisoryTab = 6;
            _activeSubTab = 4;
            _showTeamRequests = false;
            _showClientRequests = false;
            _selectedLedgerRequest = null;
          }),
        ),
      (
        label: 'Consult',
        icon: LucideIcons.messageSquare,
        selected: _activeAdvisoryTab == 7,
        onTap: () => setState(() {
          _activeAdvisoryTab = 7;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Reports',
        icon: LucideIcons.barChart2,
        selected: _activeAdvisoryTab == 8,
        onTap: () => setState(() {
          _activeAdvisoryTab = 8;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
      (
        label: 'Senior CA',
        icon: LucideIcons.userCheck,
        selected: _activeAdvisoryTab == 9,
        onTap: () => setState(() {
          _activeAdvisoryTab = 9;
          _showTeamRequests = false;
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        }),
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.015),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: items.map((item) {
            return Padding(
              padding: const EdgeInsets.only(right: 4),
              child: InkWell(
                onTap: item.onTap,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 10 : 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: item.selected
                        ? const Color(0xFFF1F5F9)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.icon,
                        size: isMobile ? 13 : 14,
                        color: item.selected
                            ? const Color(0xFF0F172A)
                            : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: isMobile ? 11.5 : 12.5,
                          fontWeight:
                              item.selected ? FontWeight.w700 : FontWeight.w500,
                          color: item.selected
                              ? const Color(0xFF0F172A)
                              : const Color(0xFF475569),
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
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MAIN CONTENT ROUTER WITH ACCOUNTING STYLE CARD CONTAINER
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMainContent(bool isMobile, bool isFirmWorkplace) {
    if (!isFirmWorkplace) {
      // FIN-PRO Business View (macOS only)
      return Container(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.01), blurRadius: 10, offset: const Offset(0, 4)),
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
                    'FIN-PRO Business Command Centre',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.stylishDarkGreen),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildMainBannerCard(),
            const SizedBox(height: 20),
            if (isMobile)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildComplianceChecklistCard(),
                  const SizedBox(height: 20),
                  _buildAccountantConnectionCard(isMobile),
                  const SizedBox(height: 20),
                  _buildPaymentHistoryCard(),
                ],
              )
            else
              Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: _buildComplianceChecklistCard(),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 2,
                        child: _buildAccountantConnectionCard(isMobile),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildPaymentHistoryCard(),
                ],
              ),
          ],
        ),
      );
    }

    // FIN-PRO Firm View
    if (_activeAdvisoryTab == 6) {
      return _buildAuditorSuiteTab(isMobile);
    }

    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.01), blurRadius: 10, offset: const Offset(0, 4)),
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
                  'FIN-PRO Advisory: ${_advisoryTabs[_activeAdvisoryTab].label}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.stylishDarkGreen),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildAdvisoryContent(isMobile),
        ],
      ),
    );
  }

  Widget _buildMainBannerCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(LucideIcons.briefcase, color: Color(0xFF15803D), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'FIN-PRO Command Centre',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.darkText),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'PROFESSIONAL LAYER',
                        style: TextStyle(
                          color: Color(0xFF15803D),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Manage audits, taxes, compliance, and client reports in one place.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComplianceChecklistCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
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
                    const Icon(LucideIcons.checkCircle, color: Color(0xFF166534), size: 16),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'FIN-PRO-Assigned Compliance Checklist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.darkText),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.check, size: 9, color: Color(0xFF15803D)),
                    SizedBox(width: 4),
                    Text(
                      'All Caught Up!',
                      style: TextStyle(color: Color(0xFF15803D), fontSize: 8.5, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            "These are the live compliance and audit actions assigned to your account by your connected FIN-PRO. Mark them as 'Completed' or 'In Progress' to sync status in real time.",
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600, height: 1.4),
          ),
          const SizedBox(height: 20),

          // Inner Empty State Card
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Center(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Color(0xFFDCFCE7),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(LucideIcons.check, color: Color(0xFF15803D), size: 24),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'No Active Tasks',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.darkText),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Your FIN-PRO Advisor hasn't assigned any compliance checklists to your email yet.",
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountantConnectionCard(bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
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
                    const Icon(LucideIcons.users, color: Color(0xFF166534), size: 16),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Accountant Connection',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.darkText),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Not Connected',
                  style: TextStyle(color: Colors.black54, fontSize: 8.5, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            "Invite your FIN-PRO Advisory Partner to securely manage your taxes, scan transactions for compliance, and compile operational financial audits in real time.",
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600, height: 1.4),
          ),
          const SizedBox(height: 16),
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: TextField(
              controller: _emailController,
              style: const TextStyle(fontSize: 12),
              decoration: const InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                hintText: "Advisor's Email Address",
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                if (_emailController.text.trim().isNotEmpty) {
                  AppSnackbar.show(context, "Invitation sent to ${_emailController.text.trim()}", type: SnackType.success);
                  _emailController.clear();
                } else {
                  AppSnackbar.show(context, "Please enter an advisor's email address.", type: SnackType.error);
                }
              },
              icon: const Icon(LucideIcons.userPlus, size: 14),
              label: const Text('Connect Advisor', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                elevation: 0,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'What you will share with your FIN-PRO:',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.darkText),
          ),
          const SizedBox(height: 12),

          // 2x2 Feature Share Grid
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildFeatureChip(
                      'Check GST & Tax',
                      'Validates input credit & status',
                      LucideIcons.checkCheck,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildFeatureChip(
                      'Analyze Invoices',
                      'Flags suspicious payments',
                      LucideIcons.fileSearch,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildFeatureChip(
                      'Map Accounts',
                      'IFRS / US GAAP layout mapping',
                      LucideIcons.layoutGrid,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildFeatureChip(
                      'Reconcile Feeds',
                      'Matches inbound ledger payments',
                      LucideIcons.refreshCw,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureChip(String title, String desc, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF166534), size: 14),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.darkText),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9, color: AppColors.secondaryText, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentHistoryCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.creditCard, color: Color(0xFF166534), size: 16),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Professional Service Payment History',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.darkText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Text(
                'No payment history recorded yet.',
                style: TextStyle(fontSize: 11, color: AppColors.secondaryText, fontStyle: FontStyle.italic),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // ADVISORY FIRM CONTENT ROUTER
  // ═══════════════════════════════════════════════════════════════
  Widget _buildAdvisoryContent(bool isMobile) {
    switch (_activeAdvisoryTab) {
      case 0:
        return _buildAdvisoryHomeTab(isMobile);
      case 1:
        return _buildAdvisoryClientsTab(isMobile);
      case 2:
        return _buildAdvisoryTasksTab(isMobile);
      case 3:
        return _buildAdvisoryTeamsTab(isMobile);
      case 4:
        return _buildAdvisoryTimeTrackingTab(isMobile);
      case 5:
        return _buildAdvisoryWorkpaperTab(isMobile);
      case 6:
        return _buildAuditorSuiteTab(isMobile);
      case 7:
        return _buildAdvisoryConsultTab(isMobile);
      case 8:
        return _buildAdvisoryReportsTab(isMobile);
      case 9:
        return _buildAdvisorySeniorCATab(isMobile);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildAdvisoryHomeTab(bool isMobile) {
    final totalClients = _taxpayerClients.length;
    final awaitingUploads = _outboundDocumentRequests
        .where((r) => (r['status'] ?? 'Pending').toString() == 'Pending')
        .length;
    final openTasks = _practiceTasks
        .where((t) => (t['status'] ?? 'Open').toString() != 'Completed')
        .length;

    final caState = ref.read(caStateProvider);
    final hasPendingClientRequests = [
      ...caState.incomingInvitations.data,
      ...caState.clientRequests.data,
    ].any((r) {
      final st = r.status.toUpperCase();
      return st == 'PENDING' || st == 'INVITED' || st == 'SENT';
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasPendingClientRequests) ...[
          const ClientConnectionRequestsCard(),
          const SizedBox(height: 16),
        ],
        // 4 Practice Stat Cards Grid
        if (isMobile)
          Column(
            children: [
              Row(
                children: [
                  _buildPracticeStatCard(
                    'Total Practice Clients',
                    '$totalClients',
                    'Active Taxpayers Portal',
                    const Color(0xFF15803D),
                    onTap: () => setState(() {
                      _activeAdvisoryTab = 1;
                      _showClientRequests = false;
                    }),
                  ),
                  const SizedBox(width: 10),
                  _buildPracticeStatCard(
                    'Awaiting Client Uploads',
                    '$awaitingUploads',
                    'View in Client Requests →',
                    const Color(0xFFD97706),
                    onTap: () => setState(() {
                      _activeAdvisoryTab = 1;
                      _showClientRequests = true;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _buildPracticeStatCard(
                    'Open Compliance Tasks',
                    '$openTasks',
                    'Filing checklist items',
                    const Color(0xFFDC2626),
                    onTap: () => setState(() => _activeAdvisoryTab = 2),
                  ),
                  const SizedBox(width: 10),
                  _buildPracticeStatCard(
                    'Timesheet Records',
                    '$_timesheetCount',
                    'Logged consulting blocks',
                    const Color(0xFF2563EB),
                    onTap: () => setState(() => _activeAdvisoryTab = 4),
                  ),
                ],
              ),
            ],
          )
        else
          Row(
            children: [
              _buildPracticeStatCard(
                'Total Practice Clients',
                '$totalClients',
                'Active Taxpayers Portal',
                const Color(0xFF15803D),
                onTap: () => setState(() {
                  _activeAdvisoryTab = 1;
                  _showClientRequests = false;
                }),
              ),
              const SizedBox(width: 12),
              _buildPracticeStatCard(
                'Awaiting Client Uploads',
                '$awaitingUploads',
                'View in Client Requests →',
                const Color(0xFFD97706),
                onTap: () => setState(() {
                  _activeAdvisoryTab = 1;
                  _showClientRequests = true;
                }),
              ),
              const SizedBox(width: 12),
              _buildPracticeStatCard(
                'Open Compliance Tasks',
                '$openTasks',
                'Filing checklist items',
                const Color(0xFFDC2626),
                onTap: () => setState(() => _activeAdvisoryTab = 2),
              ),
              const SizedBox(width: 12),
              _buildPracticeStatCard(
                'Timesheet Records',
                '$_timesheetCount',
                'Logged consulting blocks',
                const Color(0xFF2563EB),
                onTap: () => setState(() => _activeAdvisoryTab = 4),
              ),
            ],
          ),

        const SizedBox(height: 20),

        // Activity Stream & Quick Actions Grid
        if (isMobile)
          Column(
            children: [
              _buildActivityStreamCard(),
              const SizedBox(height: 16),
              _buildQuickPracticeActionsCard(),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: _buildActivityStreamCard()),
              const SizedBox(width: 20),
              Expanded(flex: 2, child: _buildQuickPracticeActionsCard()),
            ],
          ),

        const SizedBox(height: 20),

        // Rule 11(g) Audit Trail Card
        _buildRule11gAuditTrailCard(isMobile),
      ],
    );
  }

  Widget _buildAdvisoryClientsTab(bool isMobile) {
    if (_showClientRequests) {
      return _buildClientRequestsLedgerView(isMobile);
    }
    return _buildClientsTableView(isMobile);
  }

  // ═══════════════════════════════════════════════════════════════
  // CLIENTS TABLE VIEW (Matches Screenshot 1)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildClientsTableView(bool isMobile) {
    final filtered = _taxpayerClients.where((c) {
      final q = _clientSearchQuery.toLowerCase();
      if (q.isEmpty) return true;
      return (c['name'] as String).toLowerCase().contains(q) ||
          (c['email'] as String).toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Action & Search Bar Container (Matches Screenshot 1)
        if (isMobile)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.search, size: 16, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => _clientSearchQuery = v),
                        decoration: const InputDecoration(
                          hintText: 'Search taxpayers by name or email...',
                          hintStyle: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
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
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => _showClientRequests = true),
                        icon: const Icon(LucideIcons.helpCircle, size: 14, color: Color(0xFF2563EB)),
                        label: const Text(
                          'Client Requests',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFF2563EB), width: 1.2),
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final res = await showDialog<Map<String, dynamic>>(
                            context: context,
                            builder: (_) => const RegisterClientDialog(),
                          );
                          if (res != null) {
                            setState(() => _localClients.add(res));
                          }
                        },
                        icon: const Icon(LucideIcons.plus, size: 14, color: Colors.white),
                        label: const Text(
                          'Add Taxpayer Client',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF166534),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.search, size: 18, color: Color(0xFF94A3B8)),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _clientSearchQuery = v),
                    decoration: const InputDecoration(
                      hintText: 'Search taxpayers by name or email...',
                      hintStyle: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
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
                const SizedBox(width: 16),
                OutlinedButton.icon(
                  onPressed: () => setState(() => _showClientRequests = true),
                  icon: const Icon(LucideIcons.helpCircle, size: 16, color: Color(0xFF2563EB)),
                  label: const Text(
                    'Client Requests',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF2563EB)),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () async {
                    final res = await showDialog<Map<String, dynamic>>(
                      context: context,
                      builder: (_) => const RegisterClientDialog(),
                    );
                    if (res != null) {
                      setState(() => _localClients.add(res));
                    }
                  },
                  icon: const Icon(LucideIcons.plus, size: 16, color: Colors.white),
                  label: const Text(
                    'Add Taxpayer Client',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF166534),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 0,
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 14),

        // Table Header & Body
        Builder(
          builder: (context) {
            final isMacOS = AppColors.isDesktopPlatform(context);
            final tableContent = Column(
              children: [
                // Table Header Row matching Screenshot 1
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(flex: 3, child: _buildTableHeaderFilterBadge('TAXPAYER NAME')),
                      Expanded(flex: 3, child: _buildTableHeaderFilterBadge('EMAIL ADDRESS')),
                      Expanded(flex: 2, child: _buildTableHeaderFilterBadge('REGIME')),
                      Expanded(flex: 3, child: _buildTableHeaderFilterBadge('EST. GROSS INCOME')),
                      Expanded(flex: 2, child: _buildTableHeaderFilterBadge('PENDING FILINGS')),
                      Expanded(flex: 2, child: _buildTableHeaderFilterBadge('STATUS')),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Table Body Rows (only shown if taxpayers exist; empty by default matching Screenshot 1)
                if (filtered.isNotEmpty)
                  Column(
                    children: filtered.map((c) {
                      final status = c['status'] as String;
                      final isVerified = status == 'Active';
                      final isPending = status == 'Pending Audit';

                      return InkWell(
                        onTap: () => _editTaxpayerClient(c),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 13,
                                      backgroundColor: const Color(0xFFECFDF5),
                                      child: Text(
                                        (c['name'] as String).isNotEmpty
                                            ? (c['name'] as String)
                                                .split(' ')
                                                .where((w) => w.isNotEmpty)
                                                .take(2)
                                                .map((w) => w[0].toLowerCase())
                                                .join()
                                            : 'c',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF15803D),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        c['name'] as String,
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  c['email'] as String,
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  c['regime'] as String,
                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  c['estIncome'] as String,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  c['pendingFilings'] as String,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: (c['pendingFilings'] as String).contains('Up to date')
                                        ? const Color(0xFF15803D)
                                        : const Color(0xFFD97706),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: isVerified
                                        ? const Color(0xFFDCFCE7)
                                        : isPending
                                            ? const Color(0xFFFEF3C7)
                                            : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    status,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isVerified
                                          ? const Color(0xFF15803D)
                                          : isPending
                                              ? const Color(0xFFB45309)
                                              : const Color(0xFF475569),
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            );

            if (!isMacOS && isMobile) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: 760,
                  child: tableContent,
                ),
              );
            }
            return tableContent;
          },
        ),
      ],
    );
  }

  Widget _buildTableHeaderFilterBadge(String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
              letterSpacing: 0.3,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.tableBorder),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.filter, size: 8.5, color: Color(0xFF94A3B8)),
              Icon(LucideIcons.chevronDown, size: 8.5, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // CLIENT REQUESTS: OUTBOUND DOCUMENT REQUESTS LEDGER (Screenshot 2)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildClientRequestsLedgerView(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);

    final backButton = OutlinedButton.icon(
      onPressed: () {
        setState(() {
          _showClientRequests = false;
          _selectedLedgerRequest = null;
        });
      },
      icon: const Icon(LucideIcons.arrowLeft, size: 14, color: Color(0xFF0F172A)),
      label: const Text(
        'Back to Clients',
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.bold,
          color: Color(0xFF0F172A),
        ),
      ),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Color(0xFFCBD5E1)),
        backgroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    final createButton = ElevatedButton.icon(
      onPressed: () async {
        final result = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (_) => const RequestDocumentDialog(),
        );
        if (result != null) {
          setState(() {
            _outboundDocumentRequests.insert(0, result);
            _selectedLedgerRequest = result;
          });
        }
      },
      icon: const Icon(LucideIcons.plusCircle, size: 16),
      label: const Text(
        'Create Document Requisition',
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF166534),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 0,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Action Bar matching Screenshot 2
        if (!isMacOS && isMobile) ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              backButton,
              createButton,
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Text('🤝 ', style: TextStyle(fontSize: 18)),
              Expanded(
                child: Text(
                  'Outbound Document Requests Ledger',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
        ] else ...[
          Row(
            children: [
              backButton,
              const SizedBox(width: 14),
              const Text(
                '🤝 ',
                style: TextStyle(fontSize: 18),
              ),
              const Text(
                'Outbound Document Requests Ledger',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const Spacer(),
              createButton,
            ],
          ),
        ],

        const SizedBox(height: 20),
        const ClientConnectionRequestsCard(),
        const SizedBox(height: 24),

        // Main Content Area: Left Ledger + Right Collaboration Simulator (Screenshot 2)
        if (isMobile)
          Column(
            children: [
              if (_outboundDocumentRequests.isNotEmpty) ...[
                _buildLedgerListCard(),
                const SizedBox(height: 20),
              ],
              _buildCollaborationSimulatorCard(),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _outboundDocumentRequests.isEmpty
                    ? const SizedBox.shrink()
                    : _buildLedgerListCard(),
              ),
              const SizedBox(width: 24),
              SizedBox(
                width: 380,
                child: _buildCollaborationSimulatorCard(),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildLedgerListCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Builder(
            builder: (context) {
              final isMacOS = AppColors.isDesktopPlatform(context);
              final isMobile = MediaQuery.of(context).size.width < 950;
              if (!isMacOS && isMobile) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'REQUISITIONS LEDGER (${_outboundDocumentRequests.length})',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Click row to simulate collaboration',
                      style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontStyle: FontStyle.italic),
                    ),
                  ],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'REQUISITIONS LEDGER (${_outboundDocumentRequests.length})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF64748B),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Text(
                    'Click row to simulate collaboration',
                    style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontStyle: FontStyle.italic),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          if (_outboundDocumentRequests.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(36),
              child: const Column(
                children: [
                  Icon(LucideIcons.fileSpreadsheet, size: 36, color: Color(0xFF94A3B8)),
                  SizedBox(height: 12),
                  Text(
                    'No outbound document requisitions found.',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF64748B)),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Click "+ Create Document Requisition" to issue requests to taxpayers.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
            )
          else
            Column(
              children: _outboundDocumentRequests.map((req) {
                final isSelected = _selectedLedgerRequest == req;
                final priority = req['priority'] as String? ?? 'Medium';
                final status = req['status'] as String? ?? 'Awaiting Upload';

                Color priorityBg = const Color(0xFFEFF6FF);
                Color priorityColor = const Color(0xFF2563EB);
                if (priority == 'Critical') {
                  priorityBg = const Color(0xFFFEE2E2);
                  priorityColor = const Color(0xFFDC2626);
                } else if (priority == 'High') {
                  priorityBg = const Color(0xFFFEF3C7);
                  priorityColor = const Color(0xFFD97706);
                }

                Color statusBg = const Color(0xFFFEF3C7);
                Color statusColor = const Color(0xFFD97706);
                if (status.contains('Verified') || status.contains('Compliant')) {
                  statusBg = const Color(0xFFDCFCE7);
                  statusColor = const Color(0xFF15803D);
                } else if (status.contains('Uploaded') || status.contains('Review')) {
                  statusBg = const Color(0xFFEFF6FF);
                  statusColor = const Color(0xFF2563EB);
                }

                return InkWell(
                  onTap: () => setState(() => _selectedLedgerRequest = req),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? const Color(0xFF166534) : const Color(0xFFE2E8F0),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFFDCFCE7) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isSelected ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0)),
                          ),
                          child: Icon(
                            LucideIcons.fileText,
                            size: 16,
                            color: isSelected ? const Color(0xFF15803D) : const Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    req['id'] as String? ?? '',
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B)),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      req['title'] as String? ?? '',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${req['client']} • ${req['category']}',
                                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Deadline: ${req['deadline'] ?? req['date']}',
                                style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: priorityBg, borderRadius: BorderRadius.circular(6)),
                              child: Text(
                                priority,
                                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: priorityColor),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(6)),
                              child: Text(
                                status,
                                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: statusColor),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  // Right Collaboration Simulator Card (Matches Screenshot 2)
  Widget _buildCollaborationSimulatorCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🔬 Client Collaboration Simulator',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 18),

          // Dashed box matching Screenshot 2 when no request selected
          if (_selectedLedgerRequest == null)
            CustomPaint(
              painter: const _DashedRectPainter(
                color: Color(0xFFCBD5E1),
                strokeWidth: 1.2,
                dash: 4.0,
                gap: 4.0,
                radius: 12.0,
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
                child: const Center(
                  child: Text(
                    'Select a request from the ledger to simulate\ntaxpayer file uploads and audits.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 13,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            )
          else ...[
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedLedgerRequest!['id'] as String? ?? '',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _selectedLedgerRequest!['status'] as String? ?? '',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _selectedLedgerRequest!['title'] as String? ?? '',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Client: ${_selectedLedgerRequest!['client']}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  Text(
                    'Category: ${_selectedLedgerRequest!['category']}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Simulation Action 1: Upload File
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedLedgerRequest!['status'] = 'File Uploaded (signed_doc.pdf)';
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Taxpayer simulated upload: signed_doc.pdf attached!'),
                      backgroundColor: Color(0xFF2563EB),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.uploadCloud, size: 14, color: Color(0xFF2563EB)),
                label: const Text(
                  'Simulate Taxpayer File Upload (PDF)',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF93C5FD)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Simulation Action 2: Run Audit
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedLedgerRequest!['status'] = 'Verified & Compliant';
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Verification Audit complete: Requisition verified!'),
                      backgroundColor: Color(0xFF166534),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.checkCircle2, size: 14),
                label: const Text(
                  'Run Audit Verification & Approve',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Clear Selection
            Center(
              child: TextButton(
                onPressed: () => setState(() => _selectedLedgerRequest = null),
                child: const Text('Clear Selection', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _editTaxpayerClient(Map<String, dynamic> client) async {
    final incomeCtrl = TextEditingController(
      text: (client['estIncome'] as String).replaceAll('₹', ''),
    );
    String regime = client['regime'] as String;
    String status = client['status'] as String;
    String filings = client['pendingFilings'] as String;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(
            'Edit Client: ${client['name']}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: ['Old Regime', 'New Regime'].contains(regime)
                      ? regime
                      : 'Old Regime',
                  decoration: const InputDecoration(labelText: 'Tax Regime'),
                  items: const ['Old Regime', 'New Regime']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setLocal(() => regime = v ?? 'Old Regime'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: incomeCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Est. Gross Income (₹)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: [
                    '✓ Up to date',
                    '1 Pending',
                    '2 Pending',
                  ].contains(filings)
                      ? filings
                      : '✓ Up to date',
                  decoration:
                      const InputDecoration(labelText: 'Pending Filings'),
                  items: const ['✓ Up to date', '1 Pending', '2 Pending']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) =>
                      setLocal(() => filings = v ?? '✓ Up to date'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue:
                      ['Active', 'Pending Audit', 'Inactive'].contains(status)
                          ? status
                          : 'Active',
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const ['Active', 'Pending Audit', 'Inactive']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setLocal(() => status = v ?? 'Active'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
              ),
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      setState(() {
        client['regime'] = regime;
        client['estIncome'] = '₹${incomeCtrl.text.trim()}';
        client['pendingFilings'] = filings;
        client['status'] = status;
        _localRule11gAuditLogs.insert(0, {
          'time': 'Just now',
          'action': 'Updated taxpayer profile ($regime, $status)',
          'actor': _caFullName,
          'client': client['name'] as String,
        });
      });
    }
    incomeCtrl.dispose();
  }

  Widget _buildPracticeStatCard(
    String label,
    String value,
    String subtitle,
    Color subColor, {
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.secondaryText),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.darkText),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: subColor),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActivityStreamCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.fileText, color: Color(0xFF166534), size: 16),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Practice Activity Stream',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.darkText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_practiceActivities.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Center(
                child: Text(
                  'No practice activities recorded yet. Add clients or create tasks to see live updates.',
                  style: TextStyle(fontSize: 11, color: AppColors.secondaryText, fontStyle: FontStyle.italic),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            Column(
              children: _practiceActivities.take(6).map((act) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(top: 5),
                        decoration: const BoxDecoration(
                          color: Color(0xFF2563EB),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              act['title'] ?? '',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              act['subtitle'] ?? '',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                        ),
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

  Widget _buildQuickPracticeActionsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.zap, color: Color(0xFFD97706), size: 16),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Quick Practice Actions',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.darkText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildActionButton(
            label: 'Add New Practice Client',
            icon: LucideIcons.userPlus,
            onPressed: () async {
              final res = await showDialog<Map<String, dynamic>>(
                context: context,
                builder: (_) => const RegisterClientDialog(),
              );
              if (res != null && mounted) {
                setState(() {
                  _localClients.add(res);
                  _localPracticeActivities.insert(0, {
                    'title': 'Added taxpayer client: ${res['name']}',
                    'subtitle': 'Regime: ${res['regime']} • ${res['estIncome']}',
                  });
                  _localRule11gAuditLogs.insert(0, {
                    'time': 'Just now',
                    'action': 'Onboarded taxpayer client',
                    'actor': _caFullName,
                    'client': (res['name'] ?? 'Client').toString(),
                  });
                });
              }
            },
          ),
          const SizedBox(height: 10),
          _buildActionButton(
            label: 'Request Client Document',
            icon: LucideIcons.helpCircle,
            onPressed: () async {
              final res = await showDialog<Map<String, dynamic>>(
                context: context,
                builder: (_) => const RequestDocumentDialog(),
              );
              if (res != null && mounted) {
                setState(() {
                  _outboundDocumentRequests.insert(0, {
                    ...res,
                    'status': 'Pending',
                  });
                  _localPracticeActivities.insert(0, {
                    'title':
                        'Requested document: ${res['docName'] ?? res['document'] ?? 'Compliance Doc'}',
                    'subtitle': 'Due by ${res['dueDate'] ?? '2026-12-30'}',
                  });
                  _localRule11gAuditLogs.insert(0, {
                    'time': 'Just now',
                    'action': 'Issued client document request',
                    'actor': _caFullName,
                    'client': (res['client'] ?? 'Taxpayer').toString(),
                  });
                });
              }
            },
          ),
          const SizedBox(height: 10),
          _buildActionButton(
            label: 'Create Operations Task',
            icon: LucideIcons.checkSquare,
            onPressed: () async {
              final res = await showDialog<Map<String, dynamic>>(
                context: context,
                builder: (_) => const AssignTaskDialog(),
              );
              if (res != null && mounted) {
                setState(() {
                  _localTasks.insert(0, res);
                  _localPracticeActivities.insert(0, {
                    'title':
                        'Working on: "${res['title']}" for ${res['client']}',
                    'subtitle': 'Due ${res['dueDate']}',
                  });
                  _localRule11gAuditLogs.insert(0, {
                    'time': 'Just now',
                    'action': 'Created compliance task: ${res['title']}',
                    'actor': _caFullName,
                    'client': (res['client'] ?? 'Taxpayer').toString(),
                  });
                });
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRule11gAuditTrailCard(bool isMobile) {
    final taxpayerOptions = [
      'All Taxpayers',
      ..._taxpayerClients.map((c) => c['name'].toString()),
    ];
    final selectedFilter = taxpayerOptions.contains(_selectedAuditTaxpayerFilter)
        ? _selectedAuditTaxpayerFilter
        : 'All Taxpayers';
    final filteredLogs = _rule11gAuditLogs.where((log) {
      if (selectedFilter == 'All Taxpayers') return true;
      return log['client'] == selectedFilter;
    }).toList();

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMobile) ...[
            const Row(
              children: [
                Icon(
                  LucideIcons.shieldCheck,
                  size: 16,
                  color: Color(0xFF166534),
                ),
                SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Rule 11(g) Audit Trail',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            const Text(
              'Compliance logs of Chartered Accountant actions and file modifications.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 38,
              child: DropdownButtonFormField<String>(
                initialValue: selectedFilter,
                isExpanded: true,
                onChanged: (v) => setState(
                  () => _selectedAuditTaxpayerFilter = v ?? 'All Taxpayers',
                ),
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 0,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
                items: taxpayerOptions
                    .map(
                      (name) => DropdownMenuItem<String>(
                        value: name,
                        child: Text(
                          name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.shieldCheck,
                            size: 16,
                            color: Color(0xFF166534),
                          ),
                          SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              'Rule 11(g) Audit Trail',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Compliance logs of Chartered Accountant actions and file modifications.',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 220,
                  height: 38,
                  child: DropdownButtonFormField<String>(
                    initialValue: selectedFilter,
                    isExpanded: true,
                    onChanged: (v) => setState(
                      () => _selectedAuditTaxpayerFilter = v ?? 'All Taxpayers',
                    ),
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 0,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    items: taxpayerOptions
                        .map(
                          (name) => DropdownMenuItem<String>(
                            value: name,
                            child: Text(
                              name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    'Date & Time',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    'Action / Event',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Actor',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Client Context',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (filteredLogs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'No Rule 11(g) audit trail logs found.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                ),
              ),
            )
          else
            Column(
              children: filteredLogs.map((log) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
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
                          log['time'] ?? '',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          log['action'] ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          log['actor'] ?? '',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          log['client'] ?? '',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF15803D),
                          ),
                        ),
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

  Widget _buildActionButton({required String label, required IconData icon, required VoidCallback onPressed}) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 14, color: const Color(0xFF166534)),
        label: Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFFF0FDF4),
          side: const BorderSide(color: Color(0xFFBBF7D0)),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  Widget _buildAdvisoryTasksTab(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);
    final isCompact = !isMacOS && isMobile;

    final tableHeader = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: const Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              'TASK DESCRIPTION',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
                letterSpacing: 0.4,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'TAXPAYER CLIENT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
                letterSpacing: 0.4,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'DUE DATE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
                letterSpacing: 0.4,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'PRIORITY',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
                letterSpacing: 0.4,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'FILING LIFECYCLE STATUS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );

    final tableBody = Column(
      children: _practiceTasks.map((task) {
        final priority = (task['priority'] ?? 'Medium').toString();
        final status = (task['status'] ?? 'In Progress').toString();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  (task['title'] ?? '').toString(),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  (task['client'] ?? '').toString(),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.calendar,
                      size: 13,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        (task['dueDate'] ?? '').toString(),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      priority,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: status == 'Completed'
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: status == 'Completed'
                            ? const Color(0xFF86EFAC)
                            : const Color(0xFFBFDBFE),
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: ['Open', 'In Progress', 'Completed'].contains(status)
                            ? status
                            : 'In Progress',
                        isDense: true,
                        icon: const Icon(
                          LucideIcons.chevronDown,
                          size: 13,
                          color: Color(0xFF2563EB),
                        ),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: status == 'Completed'
                              ? const Color(0xFF15803D)
                              : const Color(0xFF2563EB),
                        ),
                        items: const ['Open', 'In Progress', 'Completed']
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val == null) return;
                          setState(() {
                            task['status'] = val;
                            _localRule11gAuditLogs.insert(0, {
                              'time': 'Just now',
                              'action':
                                  'Updated task "${task['title']}" to $val',
                              'actor': _caFullName,
                              'client': (task['client'] ?? '').toString(),
                            });
                          });
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.checkSquare,
                  size: 17,
                  color: Color(0xFF16A34A),
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Operational Compliance checklist',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            ElevatedButton.icon(
              onPressed: () async {
                final res = await showDialog<Map<String, dynamic>>(
                  context: context,
                  builder: (_) => const AssignTaskDialog(),
                );
                if (res != null && mounted) {
                  setState(() {
                    _localTasks.insert(0, {
                      ...res,
                      'priority': res['priority'] ?? 'Medium',
                    });
                    _localPracticeActivities.insert(0, {
                      'title':
                          'Working on: "${res['title']}" for ${res['client']}',
                      'subtitle': 'Due ${res['dueDate']}',
                    });
                    _localRule11gAuditLogs.insert(0, {
                      'time': 'Just now',
                      'action': 'Created compliance task: ${res['title']}',
                      'actor': _caFullName,
                      'client': (res['client'] ?? 'Taxpayer').toString(),
                    });
                  });
                }
              },
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text(
                'New Operations Task',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: isCompact
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 780,
                    child: Column(
                      children: [tableHeader, tableBody],
                    ),
                  ),
                )
              : Column(
                  children: [tableHeader, tableBody],
                ),
        ),
      ],
    );
  }

  Widget _buildAdvisoryTeamsTab(bool isMobile) {
    if (_showTeamRequests) {
      return _buildTeamRequestsView(isMobile);
    }
    return _buildTeamMembersTableView(isMobile);
  }

  Widget _buildTeamRequestsView(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top bar with Back to Teams button + Title matching Image 2
        if (isMobile)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _showTeamRequests = false;
                  });
                },
                icon: const Icon(LucideIcons.arrowLeft, size: 13, color: Color(0xFF334155)),
                label: const Text(
                  'Back to Teams',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              const Row(
                children: [
                  Text('✉️ ', style: TextStyle(fontSize: 16)),
                  Expanded(
                    child: Text(
                      'Team Invitations & Requests',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Approve join requests or track pending invitations.',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              ),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _showTeamRequests = false;
                  });
                },
                icon: const Icon(LucideIcons.arrowLeft, size: 14, color: Color(0xFF334155)),
                label: const Text(
                  'Back to Teams',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(width: 16),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('✉️ ', style: TextStyle(fontSize: 16)),
                      Text(
                        'Team Invitations & Requests',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Approve join requests or track pending invitations.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ],
          ),

        const SizedBox(height: 18),

        // Team Invitations & Requests from /ca/team-requests
        ...() {
          final caState = ref.watch(caStateProvider);
          final requests = caState.teamRequests.data;
          if (requests.isEmpty) {
            return [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 90, horizontal: 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFF1F5F9)),
                      ),
                      child: const Icon(
                        LucideIcons.userCheck,
                        size: 24,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No Pending Requests',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'All team invitations and member requests have been fully processed.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ];
          }
          return [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: requests.map((req) {
                  final displayName = req.name.isNotEmpty ? req.name : req.email;
                  return Container(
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
                                displayName,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              if (req.email.isNotEmpty)
                                Text(
                                  '${req.email} • ${req.role}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (req.type.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: req.type.toUpperCase() == 'INCOMING'
                                  ? const Color(0xFFDBEAFE)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              req.type,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: req.type.toUpperCase() == 'INCOMING'
                                    ? const Color(0xFF1D4ED8)
                                    : const Color(0xFF475569),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            req.status,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ),
                        if (req.type.toUpperCase() == 'INCOMING' &&
                            req.status.toUpperCase() == 'PENDING') ...[
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: caState.isSubmitting
                                ? null
                                : () async {
                                    await ref
                                        .read(caStateProvider.notifier)
                                        .acceptTeamRequest(req.id);
                                  },
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFF16A34A)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Accept',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF16A34A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton(
                            onPressed: caState.isSubmitting
                                ? null
                                : () async {
                                    await ref
                                        .read(caStateProvider.notifier)
                                        .rejectTeamRequest(req.id);
                                  },
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFDC2626)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Reject',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ];
        }(),
      ],
    );
  }

  Widget _buildTeamMembersTableView(bool isMobile) {
    final teamReqCount = ref.watch(caStateProvider).teamRequests.data.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Row matching Image 1
        if (isMobile)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Text('👥 ', style: TextStyle(fontSize: 16)),
                  Expanded(
                    child: Text(
                      'Practice Team Members',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.darkText),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Manage roles, access control, and staff associations inside your advisory firm.',
                style: TextStyle(fontSize: 11, color: AppColors.secondaryText),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ref
                            .read(caStateProvider.notifier)
                            .fetchTeamRequests(force: true);
                        setState(() {
                          _showTeamRequests = true;
                        });
                      },
                      icon: const Icon(LucideIcons.userCheck, size: 13, color: Color(0xFF2563EB)),
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Flexible(
                            child: Text(
                              'Team Requests',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                            ),
                          ),
                          if (teamReqCount > 0) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDBEAFE),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$teamReqCount',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8)),
                              ),
                            ),
                          ],
                        ],
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF2563EB), width: 1.2),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => showDialog(context: context, builder: (_) => InviteTeamDialog(
                        onSubmit: (email, role) => ref
                            .read(caStateProvider.notifier)
                            .addTeamMember(email: email, role: role),
                      )),
                      icon: const Icon(LucideIcons.plus, size: 13),
                      label: const Text(
                        'Add Team Member',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF166534),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('👥 ', style: TextStyle(fontSize: 16)),
                        Text(
                          'Practice Team Members',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.darkText),
                        ),
                      ],
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Manage roles, access control, and staff associations inside your advisory firm.',
                      style: TextStyle(fontSize: 11, color: AppColors.secondaryText),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              OutlinedButton.icon(
                onPressed: () {
                  ref
                      .read(caStateProvider.notifier)
                      .fetchTeamRequests(force: true);
                  setState(() {
                    _showTeamRequests = true;
                  });
                },
                icon: const Icon(LucideIcons.userCheck, size: 14, color: Color(0xFF2563EB)),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Team Requests', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
                    if (teamReqCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDBEAFE),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$teamReqCount',
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8)),
                        ),
                      ),
                    ],
                  ],
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF2563EB), width: 1.2),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => showDialog(context: context, builder: (_) => InviteTeamDialog(
                        onSubmit: (email, role) => ref
                            .read(caStateProvider.notifier)
                            .addTeamMember(email: email, role: role),
                      )),
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text('Add Team Member', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),

        const SizedBox(height: 18),

        // Table container matching Image 1
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.tableBorder),
            boxShadow: const [],
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tableContent = Column(
                children: [
                  // Table Header Row
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8FAFC),
                      border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: _buildColumnFilterHeader('TEAM MEMBER'),
                        ),
                        Expanded(
                          flex: 4,
                          child: _buildColumnFilterHeader('EMAIL ADDRESS'),
                        ),
                        Expanded(
                          flex: 3,
                          child: _buildColumnFilterHeader('DESIGNATION / ROLE'),
                        ),
                        Expanded(
                          flex: 2,
                          child: _buildColumnFilterHeader('STATUS'),
                        ),
                        const SizedBox(
                          width: 90,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              'ACTIONS',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkText,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Live Team Members from /ca/team-members
                  ...() {
                    final caState = ref.watch(caStateProvider);
                    final members = caState.teamMembers.data;
                    final canManage = caState.teamPermissions.data.canManageTeam;
                    if (caState.teamMembers.isLoading && members.isEmpty) {
                      return const [
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: Text(
                              'Loading team members...',
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ),
                      ];
                    }
                    if (members.isEmpty) {
                      return const [
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 28,
                          ),
                          child: Center(
                            child: Text(
                              'No team members yet.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ),
                      ];
                    }
                    return members.map((member) {
                      final displayName = member.name.isNotEmpty
                          ? member.name
                          : member.email;
                      final initial = displayName.isNotEmpty
                          ? displayName[0].toUpperCase()
                          : 'T';
                      final isActive =
                          member.status.toUpperCase() == 'ACTIVE';
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundColor: const Color(0xFFDCFCE7),
                                    child: Text(
                                      initial,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: Text(
                                member.email,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontFamily: 'monospace',
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    member.role,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF2563EB),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? const Color(0xFFF0FDF4)
                                        : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    member.status,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isActive
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 90,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: canManage
                                    ? OutlinedButton(
                                        onPressed: () async {
                                          await ref
                                              .read(caStateProvider.notifier)
                                              .removeTeamMember(member.id);
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content:
                                                  Text('Team member removed'),
                                              duration: Duration(seconds: 2),
                                            ),
                                          );
                                        },
                                        style: OutlinedButton.styleFrom(
                                          side: const BorderSide(
                                            color: Color(0xFFFECACA),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 6,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text(
                                          'Remove',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFFEF4444),
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList();
                  }(),
                ],
              );

              final isMacOS = AppColors.isDesktopPlatform(context);
              if (!isMacOS && constraints.maxWidth < 750) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 750,
                    child: tableContent,
                  ),
                );
              }
              if (constraints.maxWidth < 650) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 650,
                    child: tableContent,
                  ),
                );
              }
              return tableContent;
            },
          ),
        ),
      ],
    );
  }

  Widget _buildColumnFilterHeader(String title) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
              letterSpacing: 0.3,
            ),
          ),
        ),
        const SizedBox(width: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.tableBorder),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.filter, size: 9, color: Color(0xFF94A3B8)),
              SizedBox(width: 2),
              Icon(LucideIcons.chevronDown, size: 8, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdvisoryTimeTrackingTab(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isMobile)
          Column(
            children: [
              _buildBusinessOwnerDetailsCard(),
              const SizedBox(height: 16),
              _buildAuditSessionTimerCard(),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: _buildBusinessOwnerDetailsCard()),
              const SizedBox(width: 20),
              Expanded(flex: 2, child: _buildAuditSessionTimerCard()),
            ],
          ),
      ],
    );
  }

  Widget _buildBusinessOwnerDetailsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.user, color: Color(0xFF166534), size: 16),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Business Owner Details',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.darkText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Profile Header Box
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFDCFCE7)),
            ),
            child: Builder(
              builder: (context) {
                final isMacOS = AppColors.isDesktopPlatform(context);
                final isMobile = MediaQuery.of(context).size.width < 950;
                if (!isMacOS && isMobile) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: const Color(0xFFDCFCE7),
                            child: const Text('U', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('uhgk', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.darkText)),
                                Text('uhgk@gmail.com', style: TextStyle(fontSize: 10.5, color: AppColors.secondaryText)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(LucideIcons.messageSquare, size: 14, color: Color(0xFF166534)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('Active Client', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFFDCFCE7),
                      child: const Text('U', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('uhgk', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.darkText)),
                          Text('uhgk@gmail.com', style: TextStyle(fontSize: 10.5, color: AppColors.secondaryText)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('Active Client', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                    ),
                    const SizedBox(width: 6),
                    const Icon(LucideIcons.messageSquare, size: 14, color: Color(0xFF166534)),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 14),

          _buildDetailRow(LucideIcons.building, 'Business Name', 'rohan'),
          _buildDetailRow(LucideIcons.fileText, 'GSTIN', '07ABCDE1234F1Z5'),
          _buildDetailRow(LucideIcons.briefcase, 'Business Type', 'Proprietorship'),
          _buildDetailRow(LucideIcons.mail, 'Email', 'connectwithravi2004@gmail.com'),
          _buildDetailRow(LucideIcons.phone, 'Mobile', '9876543210'),
          _buildDetailRow(LucideIcons.mapPin, 'Address', '123 Business Street, New Delhi, Delhi - 110001, India'),
          _buildDetailRow(LucideIcons.creditCard, 'PAN', 'ABCDE1234F'),
          _buildDetailRow(LucideIcons.calendar, 'Date of Onboarding', '01/08/2026'),
          _buildDetailRow(LucideIcons.checkCircle, 'Status', 'Active', isStatus: true),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, {bool isStatus = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 13, color: Colors.grey.shade500),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: AppColors.secondaryText),
            ),
          ),
          Expanded(
            flex: 3,
            child: isStatus
                ? Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('Active', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                    ),
                  )
                : Text(
                    value,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.darkText),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuditSessionTimerCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Icon(LucideIcons.timer, color: Color(0xFF166534), size: 22),
          const SizedBox(height: 6),
          const Text('Audit Session Timer', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.darkText)),
          const SizedBox(height: 2),
          const Text('Track your professional audit hours for billing.', style: TextStyle(fontSize: 10.5, color: AppColors.secondaryText)),
          const SizedBox(height: 16),

          // Fields
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: 'uhgk',
                      isExpanded: true,
                      style: const TextStyle(fontSize: 11, color: AppColors.darkText),
                      items: const [DropdownMenuItem(value: 'uhgk', child: Text('uhgk'))],
                      onChanged: null,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                alignment: Alignment.center,
                child: const Text('8/11/2026', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.darkText)),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Container(
            height: 64,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const TextField(
              maxLines: 2,
              style: TextStyle(fontSize: 11),
              decoration: InputDecoration(
                hintText: 'Example:\nGST Return Filing (GSTR-1)\nReview Purchase Bills',
                hintStyle: TextStyle(fontSize: 10, color: Colors.black38),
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

          const SizedBox(height: 16),

          // Clock Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                Text(
                  '00:00:00',
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: AppColors.stylishDarkGreen, letterSpacing: 2),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(width: 6, height: 6, decoration: const BoxDecoration(color: Colors.grey, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    const Text('READY TO START', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 0.8)),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {},
              icon: const Icon(LucideIcons.play, size: 14),
              label: const Text('Start Audit Session', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdvisoryWorkpaperTab(bool isMobile) {
    if (_selectedWorkpaperClient != null) {
      return _buildWorkpaperChecklistView(_selectedWorkpaperClient!, isMobile);
    }

    final isMacOS = AppColors.isDesktopPlatform(context);
    final isCompact = !isMacOS && isMobile;

    final headerRow = Row(
      children: [
        Expanded(
          flex: 3,
          child: Text(
            'Client Name',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade700,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            'Email',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade700,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            'Status',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade700,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            'Checklist Progress',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade700,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            'Action',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade700,
            ),
          ),
        ),
      ],
    );

    final bodyRows = _taxpayerClients.isEmpty
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Text(
                'No clients found. Add clients first in the Clients tab.',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.secondaryText,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          )
        : Column(
            children: _taxpayerClients.map((c) {
              final name = c['name'].toString();
              final email = c['email'].toString();
              final status = c['status'].toString();
              final items = _getChecklistForClient(name);
              final doneCount = items.where((i) => i['done'] == true).length;
              final pct = items.isEmpty ? 0.0 : doneCount / items.length;
              final pctInt = (pct * 100).round();

              return Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Color(0xFFF1F5F9)),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        email,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            status,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF15803D),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: pct,
                                minHeight: 6,
                                backgroundColor: const Color(0xFFE2E8F0),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFF166534),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$pctInt%',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() => _selectedWorkpaperClient = name);
                            for (final c in ref.read(caStateProvider).clients.data) {
                              final label = c.name.isNotEmpty ? c.name : c.email;
                              if (label == name && c.id.isNotEmpty) {
                                ref
                                    .read(caStateProvider.notifier)
                                    .setSelectedClient(c.id);
                                ref
                                    .read(caStateProvider.notifier)
                                    .fetchClientWorkpaperData(c.id, force: true);
                                break;
                              }
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF166534),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Open Checklist →',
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
              );
            }).toList(),
          );

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '📝 Workpaper — Select a Client',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.darkText,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Click on a client to view and manage their audit checklist.',
            style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
          ),
          const SizedBox(height: 16),
          if (isCompact)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 680,
                child: Column(children: [headerRow, const SizedBox(height: 8), bodyRows]),
              ),
            )
          else
            Column(children: [headerRow, const SizedBox(height: 8), bodyRows]),
        ],
      ),
    );
  }

  Widget _buildWorkpaperChecklistView(String clientName, bool isMobile) {
    final items = _getChecklistForClient(clientName);
    final doneCount = items.where((i) => i['done'] == true).length;
    final total = items.length;
    final pct = total == 0 ? 0.0 : doneCount / total;
    final pctInt = (pct * 100).round();
    final allSelected = total > 0 && doneCount == total;

    final leftChecklist = Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: allSelected,
                  activeColor: const Color(0xFF166534),
                  onChanged: (val) {
                    setState(() {
                      for (final item in items) {
                        item['done'] = val ?? false;
                      }
                    });
                  },
                ),
                const Expanded(
                  child: Text(
                    'Select All Procedures',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                Text(
                  '$doneCount / $total Selected',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...List.generate(items.length, (idx) {
            final item = items[idx];
            final done = item['done'] == true;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: done,
                    activeColor: const Color(0xFF166534),
                    onChanged: (val) {
                      setState(() => item['done'] = val ?? false);
                    },
                  ),
                  Expanded(
                    child: Text(
                      item['title'].toString(),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        decoration: done ? TextDecoration.lineThrough : null,
                        color: done
                            ? const Color(0xFF64748B)
                            : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () async {
                      final ctrl = TextEditingController(
                        text: item['title'].toString(),
                      );
                      final updated = await showDialog<String>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: Colors.white,
                          title: const Text('Edit Procedure'),
                          content: TextField(controller: ctrl, maxLines: 2),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              onPressed: () =>
                                  Navigator.pop(ctx, ctrl.text.trim()),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF166534),
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Save'),
                            ),
                          ],
                        ),
                      );
                      ctrl.dispose();
                      if (updated != null && updated.isNotEmpty && mounted) {
                        setState(() => item['title'] = updated);
                      }
                    },
                    icon: const Icon(
                      LucideIcons.pencil,
                      size: 14,
                      color: Color(0xFF64748B),
                    ),
                    tooltip: 'Edit',
                  ),
                  IconButton(
                    onPressed: () => setState(() => items.removeAt(idx)),
                    icon: const Icon(
                      LucideIcons.trash2,
                      size: 14,
                      color: Color(0xFFEF4444),
                    ),
                    tooltip: 'Delete',
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _workpaperItemController,
                  style: const TextStyle(fontSize: 12.5),
                  decoration: InputDecoration(
                    hintText: 'Add dynamic custom checklist procedure...',
                    hintStyle: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF94A3B8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: () {
                  final text = _workpaperItemController.text.trim();
                  if (text.isEmpty) return;
                  setState(() {
                    items.add({'title': '${items.length + 1}. $text', 'done': false});
                    _workpaperItemController.clear();
                  });
                },
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text(
                  'Add Item',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final rightPanel = Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              const Row(
                children: [
                  Icon(
                    LucideIcons.barChart2,
                    size: 16,
                    color: Color(0xFF166534),
                  ),
                  SizedBox(width: 7),
                  Text(
                    'Audit Completion Progress',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 86,
                height: 86,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 86,
                      height: 86,
                      child: CircularProgressIndicator(
                        value: pct,
                        strokeWidth: 7,
                        backgroundColor: const Color(0xFFDCFCE7),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF166534),
                        ),
                      ),
                    ),
                    Text(
                      '$pctInt%',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '$doneCount of $total Procedures Complete',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'All steps must be checked before generating reports.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 5,
                  backgroundColor: const Color(0xFFF1F5F9),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF166534),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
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
              ...() {
                final caState = ref.read(caStateProvider);
                String? clientId;
                for (final c in caState.clients.data) {
                  final label = c.name.isNotEmpty ? c.name : c.email;
                  if (label == clientName) {
                    clientId = c.id;
                    break;
                  }
                }
                final gstStatus = clientId != null
                    ? (caState.clientGstStatusByClientId[clientId] ?? 'Not Shared')
                    : 'Not Shared';
                final isShared = gstStatus.toLowerCase() == 'shared';
                return [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isShared ? LucideIcons.unlock : LucideIcons.lock,
                        size: 15,
                        color: isShared
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'Government & Compliance Portal Credentials',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isShared
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '• $gstStatus',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isShared
                                ? const Color(0xFF15803D)
                                : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isShared
                        ? 'Portal credentials shared by $clientName.'
                        : 'Waiting for Business Owner...',
                    style: const TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ];
              }(),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    AppSnackbar.show(
                      context,
                      'Reminder sent to $clientName for portal credentials.',
                      type: SnackType.info,
                    );
                  },
                  icon: const Icon(LucideIcons.keyRound, size: 13),
                  label: const Text(
                    'Send Reminder',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() => _selectedWorkpaperClient = null);
                    ref.read(caStateProvider.notifier).setSelectedClient('');
                  },
                  icon: const Icon(LucideIcons.arrowLeft, size: 14),
                  label: const Text('Back'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF334155),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '📝 Workpaper: $clientName',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const Text(
                        'Statutory Audit & Verification Checklist',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      final rows = await ref.read(caStateProvider.notifier).getTdsHistory();
                      if (!mounted) return;
                      final mapped = rows.map<Map<String, dynamic>>((r) {
                        final m = Map<String, dynamic>.from(r);
                        return {
                          'id': (m['id'] ?? m['_id'] ?? '').toString(),
                          'client': (m['client'] ?? m['client_name'] ?? clientName).toString(),
                          'fy': (m['fy'] ?? m['financial_year'] ?? '—').toString(),
                          'section': (m['section'] ?? '—').toString(),
                          'base': (m['base'] ?? m['amount'] ?? m['base_amount'] ?? '0').toString(),
                          'tds': (m['tds'] ?? m['tds_amount'] ?? '0').toString(),
                          'date': (m['date'] ?? m['payment_date'] ?? m['due_date'] ?? '').toString(),
                        };
                      }).toList();
                      setState(() {
                        _tdsCalculationHistory
                          ..clear()
                          ..addAll(mapped);
                      });
                    } catch (_) {
                      // fall back to local cache if API unavailable
                    }
                    if (!mounted) return;
                    await showDialog(
                      context: context,
                      builder: (_) => TdsHistoryDialog(
                        entries: _tdsCalculationHistory,
                        onChanged: () => setState(() {}),
                        onDelete: (entry) async {
                          final id = (entry['id'] ?? '').toString();
                          if (id.isEmpty) return;
                          await ref.read(caStateProvider.notifier).deleteTdsRecord(id);
                        },
                      ),
                    );
                  },
                  icon: const Icon(LucideIcons.history, size: 14),
                  label: const Text('History'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF334155),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    backgroundColor: Colors.white,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final entry = await showDialog<Map<String, dynamic>>(
                      context: context,
                      builder: (_) => TdsCalculatorDialog(clientName: clientName),
                    );
                    if (entry != null && mounted) {
                      final amount = double.tryParse((entry['base'] ?? '0').toString()) ?? 0;
                      final tdsAmount = double.tryParse((entry['tds'] ?? '0').toString()) ?? 0;
                      final rateStr = (entry['rate'] ?? '').toString().replaceAll('%', '').trim();
                      final tdsRate = double.tryParse(rateStr) ?? (amount > 0 ? (tdsAmount / amount * 100) : 0);
                      final payload = <String, dynamic>{
                        'client_name': clientName,
                        'section': (entry['section'] ?? '').toString(),
                        'amount': amount,
                        'tds_rate': tdsRate,
                        'tds_amount': tdsAmount,
                        'net_payable': (amount - tdsAmount),
                        'financial_year': (entry['fy'] ?? '').toString(),
                        'payment_date': (entry['date'] ?? '').toString(),
                        // doc-style aliases
                        'base': amount,
                        'tds': tdsAmount,
                      };
                      try {
                        await ref.read(caStateProvider.notifier).saveTdsRecord(payload);
                      } catch (e) {
                        if (mounted) {
                          AppSnackbar.show(context, 'TDS save failed: $e', type: SnackType.error);
                        }
                      }
                      setState(() => _tdsCalculationHistory.insert(0, entry));
                      AppSnackbar.show(
                        context,
                        'Saved TDS entry (₹${entry['tds']}) for $clientName.',
                        type: SnackType.success,
                      );
                    }
                  },
                  icon: const Icon(LucideIcons.calculator, size: 14),
                  label: const Text('TDS Calculator'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF334155),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    backgroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (isMobile) ...[
          leftChecklist,
          const SizedBox(height: 14),
          rightPanel,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: leftChecklist),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: rightPanel),
            ],
          ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobile ? 14 : 18),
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
                runSpacing: 8,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '📁 Client Uploaded Documents',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Verify the documents uploaded by the Business Owner for auditing.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF166534),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '2 Phases Open',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: 820,
                  child: () {
                    final caState = ref.read(caStateProvider);
                    String? clientId;
                    for (final c in caState.clients.data) {
                      final label = c.name.isNotEmpty ? c.name : c.email;
                      if (label == clientName) {
                        clientId = c.id;
                        break;
                      }
                    }
                    final docs = clientId != null
                        ? (caState.clientDocumentsByClientId[clientId] ??
                            const <Map<String, dynamic>>[])
                        : const <Map<String, dynamic>>[];

                    return Column(
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Expanded(flex: 2, child: Text('Document Name', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(child: Text('File Type', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(child: Text('Uploaded By', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(child: Text('Phase', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(flex: 2, child: Text('Upload Date & Time', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(flex: 2, child: Text('Task / Checklist Item', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(child: Text('Review Status', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(child: Text('Version', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                              Expanded(child: Text('Actions', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)))),
                            ],
                          ),
                        ),
                        const Divider(height: 1, color: Color(0xFFE2E8F0)),
                        if (docs.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 26),
                            child: Center(
                              child: Text(
                                'No documents uploaded by the business owner yet.',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontStyle: FontStyle.italic,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ),
                          )
                        else
                          ...docs.map((doc) {
                            final docName = (doc['document_name'] ??
                                    doc['name'] ??
                                    doc['title'] ??
                                    '—')
                                .toString();
                            final fileType =
                                (doc['file_type'] ?? doc['type'] ?? '—')
                                    .toString();
                            final uploadedBy =
                                (doc['uploaded_by'] ?? clientName).toString();
                            final phase = (doc['phase'] ?? '—').toString();
                            final uploadedAt = (doc['created_at'] ??
                                    doc['uploaded_at'] ??
                                    '—')
                                .toString();
                            final taskItem = (doc['task_title'] ??
                                    doc['checklist_item'] ??
                                    '—')
                                .toString();
                            final reviewStatus =
                                (doc['status'] ?? 'Pending').toString();
                            final version =
                                (doc['version'] ?? 'v1').toString();
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(flex: 2, child: Text(docName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                                  Expanded(child: Text(fileType, style: const TextStyle(fontSize: 12))),
                                  Expanded(child: Text(uploadedBy, style: const TextStyle(fontSize: 12))),
                                  Expanded(child: Text(phase, style: const TextStyle(fontSize: 12))),
                                  Expanded(flex: 2, child: Text(uploadedAt, style: const TextStyle(fontSize: 12))),
                                  Expanded(flex: 2, child: Text(taskItem, style: const TextStyle(fontSize: 12))),
                                  Expanded(child: Text(reviewStatus, style: const TextStyle(fontSize: 12))),
                                  Expanded(child: Text(version, style: const TextStyle(fontSize: 12))),
                                  const Expanded(child: Text('View', style: TextStyle(fontSize: 12, color: Color(0xFF15803D), fontWeight: FontWeight.w700))),
                                ],
                              ),
                            );
                          }),
                      ],
                    );
                  }(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdvisoryConsultTab(bool isMobile) {
    final isMacOS = AppColors.isDesktopPlatform(context);
    final isCompact = !isMacOS && isMobile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 6 Summary Stat Cards (Earnings & Revenue)
        if (isCompact)
          Column(
            children: [
              Row(
                children: [
                  _buildConsultStatCard("Today's Earnings", '₹0', const Color(0xFF15803D)),
                  const SizedBox(width: 8),
                  _buildConsultStatCard('This Week', '₹0', const Color(0xFF2563EB)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _buildConsultStatCard('This Month', '₹0', const Color(0xFF2563EB)),
                  const SizedBox(width: 8),
                  _buildConsultStatCard('Pending Payments', '₹0', const Color(0xFFD97706)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _buildConsultStatCard('Paid Payments', '₹0', const Color(0xFF15803D)),
                  const SizedBox(width: 8),
                  _buildConsultStatCard('Total Revenue', '₹0', const Color(0xFF2563EB)),
                ],
              ),
            ],
          )
        else if (isMobile)
          Column(
            children: [
              Row(
                children: [
                  _buildConsultStatCard("Today's Earnings", '₹0', const Color(0xFF15803D)),
                  const SizedBox(width: 8),
                  _buildConsultStatCard('This Week', '₹0', const Color(0xFF2563EB)),
                  const SizedBox(width: 8),
                  _buildConsultStatCard('This Month', '₹0', const Color(0xFF2563EB)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _buildConsultStatCard('Pending Payments', '₹0', const Color(0xFFD97706)),
                  const SizedBox(width: 8),
                  _buildConsultStatCard('Paid Payments', '₹0', const Color(0xFF15803D)),
                  const SizedBox(width: 8),
                  _buildConsultStatCard('Total Revenue', '₹0', const Color(0xFF2563EB)),
                ],
              ),
            ],
          )
        else
          Column(
            children: [
              Row(
                children: [
                  _buildConsultStatCard("Today's Earnings", '₹0', const Color(0xFF15803D)),
                  const SizedBox(width: 12),
                  _buildConsultStatCard('This Week', '₹0', const Color(0xFF2563EB)),
                  const SizedBox(width: 12),
                  _buildConsultStatCard('This Month', '₹0', const Color(0xFF2563EB)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildConsultStatCard('Pending Payments', '₹0', const Color(0xFFD97706)),
                  const SizedBox(width: 12),
                  _buildConsultStatCard('Paid Payments', '₹0', const Color(0xFF15803D)),
                  const SizedBox(width: 12),
                  _buildConsultStatCard('Total Revenue', '₹0', const Color(0xFF2563EB)),
                ],
              ),
            ],
          ),

        const SizedBox(height: 20),

        // Billing History & Latest Unbilled Audit Session Cards Row
        if (isMobile)
          Column(
            children: [
              _buildProfessionalBillingHistoryCard(),
              const SizedBox(height: 16),
              _buildUnbilledAuditSessionCard(),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: _buildProfessionalBillingHistoryCard()),
              const SizedBox(width: 20),
              Expanded(flex: 2, child: _buildUnbilledAuditSessionCard()),
            ],
          ),
      ],
    );
  }

  Widget _buildConsultStatCard(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppColors.secondaryText)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _buildProfessionalBillingHistoryCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.scrollText, color: Color(0xFF166534), size: 16),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Professional Billing History',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.darkText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildTH('Invoice #'),
                      _buildTH('Client'),
                      _buildTH('Audit Description'),
                      _buildTH('Duration'),
                      _buildTH('Amount'),
                      _buildTH('Status'),
                      _buildTH('Action'),
                    ],
                  ),
                ),
                const Divider(height: 20, color: Color(0xFFE2E8F0)),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No billing records found',
                      style: TextStyle(fontSize: 11, color: AppColors.secondaryText, fontStyle: FontStyle.italic),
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

  Widget _buildTH(String text) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Text(text, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
    );
  }

  Widget _buildUnbilledAuditSessionCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF93C5FD).withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(LucideIcons.timer, color: Color(0xFF2563EB), size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Latest Unbilled Audit Session',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.darkText),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('Awaiting Invoice', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: Column(
              children: [
                Icon(LucideIcons.clock, size: 32, color: Colors.grey.shade400),
                const SizedBox(height: 10),
                const Text(
                  'All sessions have been billed.',
                  style: TextStyle(fontSize: 11, color: AppColors.secondaryText, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildAdvisoryReportsTab(bool isMobile) {
    final totalClients = _taxpayerClients.length;
    final completedTasks = _practiceTasks
        .where((t) => (t['status'] ?? '').toString() == 'Completed')
        .length;
    final totalTasks = _practiceTasks.length;
    final pendingDocs = _outboundDocumentRequests
        .where((r) => (r['status'] ?? 'Pending').toString() == 'Pending')
        .length;

    final kpis = [
      _buildPracticeStatCard(
        'TOTAL CLIENTS AUDITED',
        '$totalClients',
        '',
        const Color(0xFF0F172A),
      ),
      _buildPracticeStatCard(
        'TASKS COMPLETED',
        '$completedTasks / $totalTasks',
        '',
        const Color(0xFF15803D),
      ),
      _buildPracticeStatCard(
        'PENDING DOC REQUESTS',
        '$pendingDocs',
        '',
        const Color(0xFFD97706),
      ),
      _buildPracticeStatCard(
        'BILLED CONSULTING REVENUE',
        '₹0',
        '',
        const Color(0xFF2563EB),
      ),
    ];

    final tableHeader = Row(
      children: const [
        Expanded(flex: 3, child: Text('CLIENT TAXPAYER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
        Expanded(flex: 2, child: Text('FILING FORM TYPE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
        Expanded(flex: 2, child: Text('ASSESSMENT YEAR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
        Expanded(flex: 3, child: Text('FILING SEASON STATUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
        Expanded(flex: 2, child: Text('EXEMPTION STATUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
      ],
    );

    final tableRows = _taxpayerClients.asMap().entries.map((entry) {
      final idx = entry.key;
      final c = entry.value;
      final formType = idx == 0 ? 'ITR-1' : 'ITR-2';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(
                c['name'].toString(),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                formType,
                style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)),
              ),
            ),
            const Expanded(
              flex: 2,
              child: Text(
                'AY 2026-27',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
              ),
            ),
            Expanded(
              flex: 3,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Verified & Signed',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
              ),
            ),
            const Expanded(
              flex: 2,
              child: Text(
                'Verified Exemption',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF15803D),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isMobile)
          Column(
            children: [
              Row(children: [kpis[0], const SizedBox(width: 10), kpis[1]]),
              const SizedBox(height: 10),
              Row(children: [kpis[2], const SizedBox(width: 10), kpis[3]]),
            ],
          )
        else
          Row(
            children: [
              kpis[0],
              const SizedBox(width: 12),
              kpis[1],
              const SizedBox(width: 12),
              kpis[2],
              const SizedBox(width: 12),
              kpis[3],
            ],
          ),
        const SizedBox(height: 18),
        Container(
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
                  const Text(
                    '📊 Filing Compliance & Master Sheets',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkText,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      AppSnackbar.show(
                        context,
                        'Compiled Master Audit Sheet for $totalClients clients.',
                        type: SnackType.success,
                      );
                    },
                    icon: const Icon(LucideIcons.fileSpreadsheet, size: 14),
                    label: const Text(
                      'Compile Master Audit Sheet',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF166534),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (isMobile)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 680,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: tableHeader,
                        ),
                        ...tableRows,
                      ],
                    ),
                  ),
                )
              else
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: tableHeader,
                    ),
                    ...tableRows,
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdvisorySeniorCATab(bool isMobile) {
    final completedTasks = _practiceTasks
        .where((t) => (t['status'] ?? '').toString() == 'Completed')
        .length;
    final totalTasks = _practiceTasks.length;
    final signOffPct =
        totalTasks == 0 ? 0 : ((completedTasks / totalTasks) * 100).round();

    final clientContextOptions = [
      'General Advisory',
      ..._taxpayerClients.map((c) => c['name'].toString()),
    ];
    if (!clientContextOptions.contains(_seniorCaClientContext)) {
      _seniorCaClientContext = 'General Advisory';
    }

    final leftAdvisorsCard = Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Expanded(
                child: Text(
                  '👨‍💼 Added Senior CAs & Practice Consultants',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Text(
                '1 member(s)',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF16A34A), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 17,
                      backgroundColor: Color(0xFFDCFCE7),
                      child: Text(
                        'R',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'ramaniteam123',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Senior Tax Consultant',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Active',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF15803D),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'ramaniteam123@bnxmail.com',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isMobile) ...[
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF166534),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Selected ✓',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (isMobile) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {},
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF166534),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Selected ✓',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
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

    final rightConsultForm = Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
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
              Icon(LucideIcons.messageSquare, size: 15, color: Color(0xFF166534)),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Escalate / Consult Senior CA',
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
          const Text(
            'SENIOR CA / CONSULTANT',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: 'ramaniteam123 (Senior Tax Consultant)',
            isExpanded: true,
            onChanged: (_) {},
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: 'ramaniteam123 (Senior Tax Consultant)',
                child: Text(
                  'ramaniteam123 (Senior Tax Consultant)',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'CLIENT CONTEXT',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _seniorCaClientContext,
            isExpanded: true,
            onChanged: (v) =>
                setState(() => _seniorCaClientContext = v ?? 'General Advisory'),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            items: clientContextOptions
                .map(
                  (c) => DropdownMenuItem(
                    value: c,
                    child: Text(c, style: const TextStyle(fontSize: 12.5)),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          const Text(
            'REVIEW SUBJECT *',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _seniorCaSubjectCtrl,
            style: const TextStyle(fontSize: 12.5),
            decoration: InputDecoration(
              hintText: 'e.g. Sign-off on Form 3CD Clause 44...',
              hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'ADVISORY QUERY / OBSERVATION',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _seniorCaQueryCtrl,
            maxLines: 3,
            style: const TextStyle(fontSize: 12.5),
            decoration: InputDecoration(
              hintText: 'Describe audit query or variance requiring Senior CA sign-off...',
              hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                final subj = _seniorCaSubjectCtrl.text.trim();
                if (subj.isEmpty) {
                  AppSnackbar.show(
                    context,
                    'Please enter a review subject.',
                    type: SnackType.warning,
                  );
                  return;
                }
                setState(() {
                  _localRule11gAuditLogs.insert(0, {
                    'time': 'Just now',
                    'action': 'Escalated to Senior CA: $subj',
                    'actor': _caFullName,
                    'client': _seniorCaClientContext,
                  });
                  _seniorCaSubjectCtrl.clear();
                  _seniorCaQueryCtrl.clear();
                });
                AppSnackbar.show(
                  context,
                  'Consultation request sent to ramaniteam123.',
                  type: SnackType.success,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: const Text(
                'Send Consultation Request',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(isMobile ? 14 : 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isMobile) ...[
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        LucideIcons.userCheck,
                        color: Color(0xFF15803D),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🛡️ Senior CA Executive Advisory Desk',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.darkText,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Senior Audit Leadership, Quality Review & Executive Compliance Sign-off',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: const Text(
                        '• 1 Senior Advisors Listed',
                        style: TextStyle(
                          color: Color(0xFF15803D),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() => _activeAdvisoryTab = 3),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1D4ED8),
                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                        backgroundColor: const Color(0xFFEFF6FF),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Manage in Teams →',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              LucideIcons.userCheck,
                              color: Color(0xFF15803D),
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '🛡️ Senior CA Executive Advisory Desk',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.darkText,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Senior Audit Leadership, Quality Review & Executive Compliance Sign-off',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: const Text(
                        '• 1 Senior Advisors Listed',
                        style: TextStyle(
                          color: Color(0xFF15803D),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => setState(() => _activeAdvisoryTab = 3),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1D4ED8),
                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                        backgroundColor: const Color(0xFFEFF6FF),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Manage in Teams →',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 18),
              if (isMobile)
                Column(
                  children: [
                    _buildSeniorCACard(
                      'HIGH RISK / PRIORITY TASKS',
                      '0 Active',
                      'All clear & verified',
                      const Color(0xFF15803D),
                      isMobile: true,
                    ),
                    const SizedBox(height: 10),
                    _buildSeniorCACard(
                      'QUALITY SIGN-OFFS',
                      '$signOffPct% Completed',
                      '$completedTasks of $totalTasks compliance items signed',
                      const Color(0xFF15803D),
                      isMobile: true,
                    ),
                    const SizedBox(height: 10),
                    _buildSeniorCACard(
                      'SENIOR CONSULTANT DESK',
                      '1 Available',
                      'Synced directly from Teams roster',
                      const Color(0xFF2563EB),
                      isMobile: true,
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    _buildSeniorCACard(
                      'HIGH RISK / PRIORITY TASKS',
                      '0 Active',
                      'All clear & verified',
                      const Color(0xFF15803D),
                    ),
                    const SizedBox(width: 12),
                    _buildSeniorCACard(
                      'QUALITY SIGN-OFFS',
                      '$signOffPct% Completed',
                      '$completedTasks of $totalTasks compliance items signed',
                      const Color(0xFF15803D),
                    ),
                    const SizedBox(width: 12),
                    _buildSeniorCACard(
                      'SENIOR CONSULTANT DESK',
                      '1 Available',
                      'Synced directly from Teams roster',
                      const Color(0xFF2563EB),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (isMobile) ...[
          leftAdvisorsCard,
          const SizedBox(height: 14),
          rightConsultForm,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: leftAdvisorsCard),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: rightConsultForm),
            ],
          ),
      ],
    );
  }

  Widget _buildSeniorCACard(String label, String value, String subtitle, Color subColor, {bool isMobile = false}) {
    final cardContent = Container(
      width: isMobile ? double.infinity : null,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppColors.secondaryText, letterSpacing: 0.5),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: subColor),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: subColor),
          ),
        ],
      ),
    );

    if (isMobile) {
      return cardContent;
    }
    return Expanded(child: cardContent);
  }

  Widget _buildClientCard(String name, String ref, String status, String phone) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(8)),
            child: const Icon(LucideIcons.building, color: Color(0xFF15803D), size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text('Ref: $ref • Ph: $phone', style: const TextStyle(fontSize: 10.5, color: AppColors.secondaryText)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(6)),
            child: Text(status, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(String task, String due, String status) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.checkSquare, color: Color(0xFF166534), size: 16),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(due, style: const TextStyle(fontSize: 10.5, color: AppColors.secondaryText)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(6)),
            child: Text(status, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFFB45309))),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamCard(String name, String role, String email) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: const Color(0xFFDCFCE7),
            child: Text(name.substring(0, 1), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text('$role • $email', style: const TextStyle(fontSize: 10.5, color: AppColors.secondaryText)),
              ],
            ),
          ),
        ],
      ),
    );
  }


}

// ═══════════════════════════════════════════════════════════════
// STICKY TAB NAV DELEGATE
// ═══════════════════════════════════════════════════════════════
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
    return child;
  }

  @override
  bool shouldRebuild(_StickyTabNavDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

// ═══════════════════════════════════════════════════════════════
// DASHED RECTANGLE BORDER PAINTER (Matches Screenshot 2)
// ═══════════════════════════════════════════════════════════════
class _DashedRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;
  final double dash;
  final double radius;

  const _DashedRectPainter({
    this.color = const Color(0xFFCBD5E1),
    this.strokeWidth = 1.2,
    this.dash = 4.0,
    this.gap = 4.0,
    this.radius = 12.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);

    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final length = math.min(dash, metric.length - distance);
        final extract = metric.extractPath(distance, distance + length);
        canvas.drawPath(extract, paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRectPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.dash != dash ||
        oldDelegate.gap != gap ||
        oldDelegate.radius != radius;
  }
}


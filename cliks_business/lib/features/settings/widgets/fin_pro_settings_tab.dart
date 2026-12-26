import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/navigation/navigation_provider.dart';
import '../../../data/account_provider.dart';
import '../../billing/audit_center/models/ca_models.dart';
import '../../billing/audit_center/providers/ca_state_provider.dart';
import '../../billing/widgets/verify_icai_dialog.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../data/business_settings_repository.dart';

/// Settings -> Customization -> FIN-PRO tab connected to `/ca/icai-verification`
/// and `/ca/finpro/activate`.
class FinProSettingsTab extends ConsumerStatefulWidget {
  const FinProSettingsTab({super.key});

  @override
  ConsumerState<FinProSettingsTab> createState() => _FinProSettingsTabState();
}

class _FinProSettingsTabState extends ConsumerState<FinProSettingsTab> {
  String? _subscribingPlan;
  bool _multiCurrencyLedgers = false;
  bool _aiPredictiveCashflow = true;
  bool _smartAuditTrailGstSync = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(caStateProvider.notifier).fetchIcaiVerification();
      _loadFinProSettings();
    });
  }

  BusinessSettingsRepository _settingsRepo() {
    final email = ref.read(activeAccountProvider).email.trim();
    final scope = ref.read(selectedShowroomScopeProvider).trim();
    final branchId = (scope.isEmpty || scope == 'All Showrooms') ? null : scope;
    return BusinessSettingsRepository(accountEmail: email, branchId: branchId);
  }

  Future<void> _loadFinProSettings() async {
    try {
      final data = await _settingsRepo().load();
      if (!mounted) return;
      bool parseBool(dynamic v, bool fallback) {
        if (v is bool) return v;
        if (v is num) return v != 0;
        if (v is String) {
          final s = v.trim().toLowerCase();
          if (s == 'true' || s == '1') return true;
          if (s == 'false' || s == '0') return false;
        }
        return fallback;
      }

      setState(() {
        _multiCurrencyLedgers = parseBool(
          data['multiCurrencyLedgers'] ?? data['multi_currency_ledgers'],
          _multiCurrencyLedgers,
        );
        _aiPredictiveCashflow = parseBool(
          data['aiPredictiveCashflow'] ?? data['ai_predictive_cashflow'],
          _aiPredictiveCashflow,
        );
        _smartAuditTrailGstSync = parseBool(
          data['smartAuditTrailGstSync'] ?? data['smart_audit_trail_gst_sync'],
          _smartAuditTrailGstSync,
        );
      });
    } catch (_) {
      // Non-blocking: retain defaults if settings endpoint unavailable
    }
  }

  Future<void> _updateFinProToggle(String key, bool value) async {
    setState(() {
      if (key == 'multiCurrencyLedgers') _multiCurrencyLedgers = value;
      if (key == 'aiPredictiveCashflow') _aiPredictiveCashflow = value;
      if (key == 'smartAuditTrailGstSync') _smartAuditTrailGstSync = value;
    });
    try {
      await _settingsRepo().save({key: value});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save setting: $e'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleSubscribe(String planName) async {
    if (_subscribingPlan != null) return;
    setState(() => _subscribingPlan = planName);
    try {
      await ref.read(caStateProvider.notifier).activateFinPro(planName);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$planName activated successfully.'),
          backgroundColor: const Color(0xFF15803D),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to activate $planName: $e'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _subscribingPlan = null);
      }
    }
  }

  void _openVerifyDialog(CaVerificationModel current) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => VerifyIcaiDialog(
        initialName: current.fullName.isNotEmpty ? current.fullName : null,
        initialFirm: current.firmName.isNotEmpty ? current.firmName : null,
        initialRegNo: current.membershipNumber.isNotEmpty
            ? current.membershipNumber
            : null,
        initialDesignation: current.associateFellow.isNotEmpty
            ? current.associateFellow
            : null,
        initialChapter: current.region.isNotEmpty ? current.region : null,
        onVerified: (name, firm, regNo, designation, chapter) async {
          try {
            await ref.read(caStateProvider.notifier).submitIcaiVerification({
              'full_name': name,
              'firm_name': firm,
              'membership_no': regNo,
              'associate_fellow': designation,
              'region': chapter,
              'cop_status': 'ACTIVE',
            });
          } catch (e) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('ICAI submission failed: $e'),
                backgroundColor: const Color(0xFFDC2626),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
      ),
    );
  }

  void _showDossierDialog(CaVerificationModel v) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        LucideIcons.shieldCheck,
                        color: Color(0xFF15803D),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ICAI Verification Dossier',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Official Chartered Accountant Credentials',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(LucideIcons.x, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                const SizedBox(height: 16),
                _DossierRow(label: 'Full Name', value: v.fullName),
                _DossierRow(label: 'Firm Name', value: v.firmName),
                _DossierRow(label: 'Membership No.', value: v.membershipNumber),
                _DossierRow(label: 'Email', value: v.email),
                _DossierRow(label: 'COP Status', value: v.copStatus),
                _DossierRow(label: 'Designation', value: v.associateFellow),
                _DossierRow(label: 'Regional Council', value: v.region),
                _DossierRow(label: 'Address', value: v.address),
                _DossierRow(label: 'Verification Status', value: v.status),
                if (v.verifiedAt.isNotEmpty)
                  _DossierRow(
                    label: 'Verified At',
                    value: _formatTimestamp(v.verifiedAt),
                  ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Widget build(BuildContext context) {
    final caState = ref.watch(caStateProvider);
    final verificationState = caState.icaiVerification;
    final v = verificationState.data;
    final isMobile = MediaQuery.of(context).size.width < 720;

    if (verificationState.isLoading &&
        v.status == 'UNVERIFIED' &&
        v.fullName.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF15803D)),
              SizedBox(height: 14),
              Text(
                'Loading ICAI verification status...',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      );
    }

    if (verificationState.hasError && v.fullName.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFECACA)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(LucideIcons.circleAlert, color: Color(0xFFDC2626)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Unable to load ICAI verification',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF991B1B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                verificationState.error ?? 'Unknown error',
                style: const TextStyle(fontSize: 13, color: Color(0xFF7F1D1D)),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => ref
                    .read(caStateProvider.notifier)
                    .fetchIcaiVerification(force: true),
                icon: const Icon(LucideIcons.refreshCw, size: 14),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (v.isVerified) ...[
            _buildVerifiedBanner(v, isMobile: isMobile),
            const SizedBox(height: 16),
            if (v.isSubscribed) ...[
              _buildUnlockedAdvisoryCard(v),
              const SizedBox(height: 16),
              _buildSubscribedWorkspaceSection(v, isMobile),
            ] else ...[
              _buildSubscriptionStatusCard(v),
              const SizedBox(height: 16),
              _buildPlansGrid(isMobile, caState.isSubmitting),
              const SizedBox(height: 16),
              _buildUnlockedAdvisoryCard(v),
              const SizedBox(height: 16),
              _buildSubscribedWorkspaceSection(v, isMobile),
            ],
          ] else ...[
            _buildUnlockedAdvisoryCard(v),
            const SizedBox(height: 16),
            _buildSubscribedWorkspaceSection(v, isMobile),
          ],
        ],
      ),
    );
  }

  Widget _buildVerifiedBanner(CaVerificationModel v, {bool isMobile = false}) {
    final badgeIcon = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: const Color(0xFF16A34A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        LucideIcons.shieldCheck,
        color: Colors.white,
        size: 22,
      ),
    );
    final detailsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF15803D),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'ICAI VERIFIED & APPROVED',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            Text(
              'ICAI #${v.membershipNumber.isNotEmpty ? v.membershipNumber : '—'}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF15803D),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Verified Chartered Accountant — ${v.associateFellow.isNotEmpty ? v.associateFellow : 'Member'}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Your ICAI credentials have been officially authenticated by the administrator. Full access to FIN-PRO advisory modules and practice tools is unlocked.',
          style: TextStyle(
            fontSize: 13,
            color: Color(0xFF334155),
            height: 1.45,
          ),
        ),
        if (v.fullName.isNotEmpty || v.firmName.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              if (v.fullName.isNotEmpty)
                Text(
                  'Member: ${v.fullName}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF166534),
                  ),
                ),
              if (v.firmName.isNotEmpty)
                Text(
                  'Firm: ${v.firmName}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF166534),
                  ),
                ),
              if (v.copStatus.isNotEmpty)
                Text(
                  'COP: ${v.copStatus}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF166534),
                  ),
                ),
            ],
          ),
        ],
      ],
    );

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF86EFAC), width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMobile) ...[
            badgeIcon,
            const SizedBox(height: 12),
            detailsColumn,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                badgeIcon,
                const SizedBox(width: 14),
                Expanded(child: detailsColumn),
              ],
            ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => _showDossierDialog(v),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF0F172A),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'View Dossier',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  String _resolvePlanName(CaVerificationModel v) {
    final raw = v.subscription?['plan_name'] ??
        v.subscription?['planName'] ??
        v.subscription?['plan'];
    if (raw != null && raw.toString().trim().isNotEmpty) {
      return raw.toString().trim();
    }
    return 'Fin-Pro Solo';
  }

  void _openFinProDashboard() {
    ref
        .read(navigationProvider.notifier)
        .setModuleAndRoute(AppModule.books, AppRoute.auditHub);
  }

  Widget _buildUnlockedAdvisoryCard(CaVerificationModel v) {
    final planName = v.isSubscribed ? _resolvePlanName(v) : 'Open Access';
    final planLabel = v.isSubscribed
        ? (planName.toLowerCase().contains('plan')
            ? planName
            : '$planName Plan')
        : 'Open Access';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 680;
          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Icon(
                    LucideIcons.circleCheck,
                    size: 20,
                    color: Color(0xFF16A34A),
                  ),
                  const Text(
                    'FIN-PRO Advisory Suite Unlocked & Active',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      planLabel,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'FIN-PRO Command Centre is unlocked for everyone. Launch the dashboard to manage audits, ledgers, and compliance workflows.',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                  height: 1.45,
                ),
              ),
            ],
          );

          final cta = ElevatedButton.icon(
            onPressed: _openFinProDashboard,
            icon: const Icon(LucideIcons.externalLink, size: 15),
            iconAlignment: IconAlignment.end,
            label: const Text(
              'Open FIN-PRO Dashboard',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                info,
                const SizedBox(height: 14),
                cta,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 16),
              cta,
            ],
          );
        },
      ),
    );
  }

  Widget _buildSubscribedWorkspaceSection(
    CaVerificationModel v,
    bool isMobile,
  ) {
    final planName = _resolvePlanName(v);
    final analyticsCard = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.zap, size: 17, color: Color(0xFF15803D)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Professional Ledger & AI Analytics',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _FinProFeatureToggleRow(
            title: 'Multi-Currency Ledgers',
            subtitle:
                'Enable cross-border entries with real-time currency conversions and daily forex adjustments.',
            value: _multiCurrencyLedgers,
            onChanged: (val) => _updateFinProToggle('multiCurrencyLedgers', val),
          ),
          const SizedBox(height: 12),
          _FinProFeatureToggleRow(
            title: 'AI Predictive Cashflow Projections',
            subtitle:
                'Activate self-learning neural engines to forecast cash runways, collections, and burn rates.',
            value: _aiPredictiveCashflow,
            onChanged: (val) => _updateFinProToggle('aiPredictiveCashflow', val),
          ),
          const SizedBox(height: 12),
          _FinProFeatureToggleRow(
            title: 'Smart Audit Trail GST Sync',
            subtitle:
                'Maintain a cryptographically hashed log of every invoice action with instant tax node parity.',
            value: _smartAuditTrailGstSync,
            onChanged: (val) => _updateFinProToggle('smartAuditTrailGstSync', val),
          ),
        ],
      ),
    );

    final platinumCard = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.crown, size: 17, color: Color(0xFFFBBF24)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'FIN-PRO PLATINUM SUITE',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'AUDITOR LICENSE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF94A3B8),
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'FIN-PRO',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'ACTIVE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      LucideIcons.zap,
                      size: 20,
                      color: Color(0xFFF59E0B),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                const SizedBox(height: 14),
                _PlatinumInfoRow(
                  label: 'ICAI Reg Number',
                  value: v.membershipNumber.isNotEmpty
                      ? '#${v.membershipNumber}'
                      : 'Open Access',
                  valueColor: const Color(0xFF10B981),
                ),
                const SizedBox(height: 10),
                _PlatinumInfoRow(
                  label: 'Active Tier',
                  value: v.isSubscribed ? planName : 'Open Access',
                  valueColor: Colors.white,
                ),
                const SizedBox(height: 10),
                _PlatinumInfoRow(
                  label: 'COP Status',
                  value: v.copStatus.isNotEmpty ? v.copStatus : 'ACTIVE',
                  valueColor: const Color(0xFF10B981),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: _openFinProDashboard,
              icon: const Icon(LucideIcons.externalLink, size: 15),
              iconAlignment: IconAlignment.end,
              label: const Text(
                'Launch FIN-PRO Dashboard',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (isMobile) {
      return Column(
        children: [
          analyticsCard,
          const SizedBox(height: 16),
          platinumCard,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 3, child: analyticsCard),
        const SizedBox(width: 16),
        Expanded(flex: 2, child: platinumCard),
      ],
    );
  }

  Widget _buildSubscriptionStatusCard(CaVerificationModel v) {
    final activePlan = v.subscription?['plan_name'] ??
        v.subscription?['planName'] ??
        v.subscription?['plan'] ??
        'FIN-PRO Active';

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                v.isSubscribed ? LucideIcons.badgeCheck : LucideIcons.crown,
                size: 20,
                color: v.isSubscribed
                    ? const Color(0xFF15803D)
                    : const Color(0xFFD97706),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  v.isSubscribed
                      ? 'FIN-PRO Subscription Active — $activePlan'
                      : 'ICAI Verified ✓ Choose Your FIN-PRO Subscription',
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            v.isSubscribed
                ? 'Your FIN-PRO auditor workspace and statutory compliance modules are active.'
                : 'Your professional credentials have been validated! Select a FIN-PRO plan below to activate your auditor workspace and unlock the dashboard.',
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF64748B),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: v.isSubscribed
                  ? const Color(0xFFDCFCE7)
                  : const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              v.isSubscribed
                  ? 'Active Auditor Workspace'
                  : 'Subscription Required for Dashboard',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: v.isSubscribed
                    ? const Color(0xFF15803D)
                    : const Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlansGrid(bool isMobile, bool isSubmitting) {
    final soloCard = _FinProPlanCard(
      eyebrow: 'INDIVIDUAL PRACTICE',
      title: 'Fin-Pro Solo',
      price: '₹999',
      period: '/ year',
      description:
          'Designed for sole practitioner Chartered Accountants managing SME tax filings and audit compliance.',
      features: const [
        '50 Connected SME Clients',
        'Automated CARO 2020 Working Papers',
        'Real-Time GST & TDS Audit Scanners',
        'Statutory Disclosures & Export Suite',
      ],
      buttonLabel: 'Subscribe to Fin-Pro Solo',
      isDark: false,
      isLoading: _subscribingPlan == 'Fin-Pro Solo',
      isDisabled: isSubmitting,
      onPressed: () => _handleSubscribe('Fin-Pro Solo'),
    );

    final firmCard = _FinProPlanCard(
      eyebrow: 'FULL CA PRACTICE',
      title: 'Fin-Pro Firm',
      price: '₹1,499',
      period: '/ year',
      description:
          'Built for multi-partner CA firms with team delegation, client vaults, and priority statutory workflows.',
      features: const [
        'Unlimited Connected SME Clients',
        'Multi-Partner & Article Team Delegation',
        'Client Document Vault & Requisitions',
        'Full CARO 2020, 3CD & Audit Trail Suite',
      ],
      buttonLabel: 'Subscribe to Fin-Pro Firm',
      isDark: true,
      badgeText: 'RECOMMENDED',
      isLoading: _subscribingPlan == 'Fin-Pro Firm',
      isDisabled: isSubmitting,
      onPressed: () => _handleSubscribe('Fin-Pro Firm'),
    );

    if (isMobile) {
      return Column(
        children: [
          soloCard,
          const SizedBox(height: 16),
          firmCard,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: soloCard),
        const SizedBox(width: 16),
        Expanded(child: firmCard),
      ],
    );
  }

  Widget _buildPendingBanner(CaVerificationModel v) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.clock, color: Color(0xFFD97706), size: 22),
              const SizedBox(width: 10),
              const Text(
                'ICAI Verification Pending Review',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Your ICAI membership #${v.membershipNumber.isNotEmpty ? v.membershipNumber : '—'} is currently under administrator review.',
            style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => _showDossierDialog(v),
                child: const Text('View Dossier'),
              ),
              ElevatedButton.icon(
                onPressed: () => ref
                    .read(caStateProvider.notifier)
                    .fetchIcaiVerification(force: true),
                icon: const Icon(LucideIcons.refreshCw, size: 14),
                label: const Text('Refresh Status'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUnverifiedBanner(CaVerificationModel v) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 650;

        final verifyBtn = ElevatedButton.icon(
          onPressed: () => _openVerifyDialog(v),
          icon: const Icon(LucideIcons.shieldCheck, size: 16),
          label: const Text(
            'Verify ICAI Credentials',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );

        final gateIcon = Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFDBEAFE),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            LucideIcons.award,
            color: Color(0xFF2563EB),
            size: 22,
          ),
        );

        final gateInfo = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'VERIFICATION REQUIRED',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Chartered Accountant (ICAI) Credential Gate',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'FIN-PRO is exclusively accessible to certified Chartered Accountants with an active Certificate of Practice (COP). Only verified CA professionals can access this suite.',
              style: TextStyle(
                fontSize: 12.5,
                color: Color(0xFF475569),
                height: 1.45,
              ),
            ),
          ],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (v.isRejected && v.rejectionReason.isNotEmpty) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  'Previous verification rejected: ${v.rejectionReason}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF991B1B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            Container(
              padding: EdgeInsets.all(isCompact ? 16 : 20),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF93C5FD)),
              ),
              child: isCompact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            gateIcon,
                            const SizedBox(width: 12),
                            Expanded(child: gateInfo),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(width: double.infinity, child: verifyBtn),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        gateIcon,
                        const SizedBox(width: 16),
                        Expanded(child: gateInfo),
                        const SizedBox(width: 16),
                        verifyBtn,
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 18 : 28,
                vertical: isCompact ? 28 : 40,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.lock,
                      size: 22,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'FIN-PRO Dashboard & Subscription Locked',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: const Text(
                      'To access FIN-PRO subscriptions and open the auditor dashboard, you must first verify your ICAI registration credentials above.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () => _openVerifyDialog(v),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF166534),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Verify ICAI Credentials Now',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FinProPlanCard extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String price;
  final String period;
  final String description;
  final List<String> features;
  final String buttonLabel;
  final bool isDark;
  final String? badgeText;
  final bool isLoading;
  final bool isDisabled;
  final VoidCallback onPressed;

  const _FinProPlanCard({
    required this.eyebrow,
    required this.title,
    required this.price,
    required this.period,
    required this.description,
    required this.features,
    required this.buttonLabel,
    required this.isDark,
    required this.isLoading,
    required this.isDisabled,
    required this.onPressed,
    this.badgeText,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isDark ? const Color(0xFF0F172A) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final bodyColor =
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF64748B);
    final eyebrowColor =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFF2563EB);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: eyebrowColor,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    price,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    period,
                    style: TextStyle(fontSize: 13, color: bodyColor),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                description,
                style: TextStyle(fontSize: 13, color: bodyColor, height: 1.45),
              ),
              const SizedBox(height: 18),
              ...features.map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.circleCheck,
                        size: 16,
                        color: isDark
                            ? const Color(0xFF4ADE80)
                            : const Color(0xFF16A34A),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          f,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFF334155),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: isDark
                    ? ElevatedButton(
                        onPressed: isDisabled ? null : onPressed,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF59E0B),
                          foregroundColor: const Color(0xFF0F172A),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          isLoading ? 'Activating...' : buttonLabel,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    : OutlinedButton(
                        onPressed: isDisabled ? null : onPressed,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2563EB),
                          side: const BorderSide(
                            color: Color(0xFF2563EB),
                            width: 1.3,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          isLoading ? 'Activating...' : buttonLabel,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
        if (badgeText != null)
          Positioned(
            top: -10,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                badgeText!,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FinProFeatureToggleRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _FinProFeatureToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: const Color(0xFF065F46),
            activeThumbColor: Colors.white,
          ),
        ],
      ),
    );
  }
}

class _PlatinumInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _PlatinumInfoRow({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF94A3B8),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: valueColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _DossierRow extends StatelessWidget {
  final String label;
  final String value;

  const _DossierRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : '—',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

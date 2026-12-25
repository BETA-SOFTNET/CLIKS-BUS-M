import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../widgets/app_ui_kit.dart';
import '../../billing/loyalty/models/loyalty_models.dart';
import '../../billing/loyalty/providers/loyalty_state_provider.dart';
import '../../billing/loyalty/widgets/adjust_points_dialog.dart';

/// Books -> Sales -> Loyalty Points & Rewards (`/sales/loyalty`).
class RewardsPage extends ConsumerStatefulWidget {
  const RewardsPage({super.key});

  @override
  ConsumerState<RewardsPage> createState() => _RewardsPageState();
}

class _RewardsPageState extends ConsumerState<RewardsPage> {
  int _activeTab = 0;

  // Editable form state synced from GET /loyalty/program-settings
  bool _programActive = false;
  bool _roundDownPoints = true;
  bool _enableTiers = false;
  bool _printBalanceOnReceipt = false;
  bool _printEarnedOnInvoice = true;
  bool _smsWhatsAppAlerts = false;
  final TextEditingController _programNameCtrl = TextEditingController();
  final TextEditingController _spendPerPointCtrl = TextEditingController();
  final TextEditingController _minInvoiceSpendCtrl = TextEditingController();

  final TextEditingController _pointValueCtrl = TextEditingController();
  final TextEditingController _minPointsRedeemCtrl = TextEditingController();
  final TextEditingController _maxClaimPctCtrl = TextEditingController();
  final TextEditingController _maxPointsCapCtrl = TextEditingController();
  String _expiryPolicy = 'Never Expire (Lifetime validity)';

  static const List<String> _expiryOptions = [
    'Never Expire (Lifetime validity)',
    '3 Months from invoice date',
    '6 Months from invoice date',
    '1 Year (12 Months)',
    '2 Years (24 Months)',
  ];

  final TextEditingController _customerSearchCtrl = TextEditingController();

  bool _hydratedOnce = false;
  LoyaltyProgramSettingsModel? _lastHydratedSettings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(loyaltyStateProvider.notifier).loadAll();
    });
  }

  @override
  void dispose() {
    _programNameCtrl.dispose();
    _spendPerPointCtrl.dispose();
    _minInvoiceSpendCtrl.dispose();
    _pointValueCtrl.dispose();
    _minPointsRedeemCtrl.dispose();
    _maxClaimPctCtrl.dispose();
    _maxPointsCapCtrl.dispose();
    _customerSearchCtrl.dispose();
    super.dispose();
  }

  void _hydrateFormFromSettings(LoyaltyProgramSettingsModel s) {
    _lastHydratedSettings = s;
    _hydratedOnce = true;
    _programActive = s.loyaltyEnabled;
    _roundDownPoints = s.roundDownPoints ?? true;
    _enableTiers = s.enableTiers;
    _printBalanceOnReceipt = s.printBalanceOnReceipt ?? false;
    _printEarnedOnInvoice = s.printEarnedOnInvoice ?? true;
    _smsWhatsAppAlerts = s.smsWhatsAppAlerts ?? false;
    _programNameCtrl.text = s.customProgramName;
    _spendPerPointCtrl.text = s.loyaltyRsPer1Point == s.loyaltyRsPer1Point.roundToDouble()
        ? s.loyaltyRsPer1Point.round().toString()
        : s.loyaltyRsPer1Point.toString();
    final minSpend = s.minInvoiceSpend ?? 0.0;
    _minInvoiceSpendCtrl.text = minSpend == minSpend.roundToDouble()
        ? minSpend.round().toString()
        : minSpend.toString();
    _pointValueCtrl.text = s.pointValueCurrency.toString();
    _minPointsRedeemCtrl.text = s.minPointsToRedeem.toString();
    _maxClaimPctCtrl.text = s.loyaltyMaxClaimPercent == s.loyaltyMaxClaimPercent.roundToDouble()
        ? s.loyaltyMaxClaimPercent.round().toString()
        : s.loyaltyMaxClaimPercent.toString();
    _maxPointsCapCtrl.text = s.maxPointsPerOrder.toString();
  }

  double get _pointValue {
    final v = double.tryParse(_pointValueCtrl.text.trim()) ??
        (_lastHydratedSettings?.pointValueCurrency ?? 0.0);
    return v >= 0 ? v : 0.0;
  }

  double get _spendPerPoint {
    final v = double.tryParse(_spendPerPointCtrl.text.trim()) ??
        (_lastHydratedSettings?.loyaltyRsPer1Point ?? 0.0);
    return v > 0 ? v : 0.0;
  }

  Future<void> _saveCustomizations(LoyaltyState state) async {
    final base = state.settings ?? const LoyaltyProgramSettingsModel();
    final draft = base.copyWith(
      loyaltyEnabled: _programActive,
      customProgramName: _programNameCtrl.text.trim(),
      loyaltyRsPer1Point: double.tryParse(_spendPerPointCtrl.text.trim()) ?? -1,
      pointValueCurrency: double.tryParse(_pointValueCtrl.text.trim()) ?? -1,
      minPointsToRedeem: int.tryParse(_minPointsRedeemCtrl.text.trim()) ?? 0,
      maxPointsPerOrder: int.tryParse(_maxPointsCapCtrl.text.trim()) ?? 0,
      loyaltyMaxClaimPercent: double.tryParse(_maxClaimPctCtrl.text.trim()) ?? 0,
      enableTiers: _enableTiers,
      minInvoiceSpend: double.tryParse(_minInvoiceSpendCtrl.text.trim()) ?? 0.0,
      roundDownPoints: _roundDownPoints,
      printBalanceOnReceipt: _printBalanceOnReceipt,
      printEarnedOnInvoice: _printEarnedOnInvoice,
      smsWhatsAppAlerts: _smsWhatsAppAlerts,
    );

    try {
      final saved = await ref.read(loyaltyStateProvider.notifier).saveSettings(draft);
      if (!mounted) return;
      setState(() => _hydrateFormFromSettings(saved));
      AppSnackbar.show(
        context,
        'Loyalty program settings saved and verified with server.',
        type: SnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.toString(), type: SnackType.error);
    }
  }

  Future<void> _confirmResetReload() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reload Saved Settings?'),
        content: const Text(
          'A dedicated server reset-defaults endpoint is not exposed by the backend. Reloading will discard unsaved edits and restore the latest persisted configuration from GET /loyalty/program-settings without modifying customer balances or audit history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF14532D),
              foregroundColor: Colors.white,
            ),
            child: const Text('Reload from Server'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _hydratedOnce = false;
    await ref.read(loyaltyStateProvider.notifier).loadSettings();
    if (!mounted) return;
    final s = ref.read(loyaltyStateProvider).settings;
    if (s != null) {
      setState(() => _hydrateFormFromSettings(s));
      AppSnackbar.show(
        context,
        'Restored persisted loyalty configuration from server.',
        type: SnackType.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loyaltyStateProvider);

    if (state.settings != null &&
        (!_hydratedOnce ||
            (!state.isSavingSettings && state.settings != _lastHydratedSettings))) {
      _hydrateFormFromSettings(state.settings!);
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 760;
    final paddingVal = isMobile ? 14.0 : 28.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          paddingVal,
          paddingVal,
          paddingVal,
          isMobile ? 112.0 : paddingVal,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isMobile) ...[
              _buildMobileHubCard(state),
              const SizedBox(height: 14),
            ] else ...[
              _buildHeader(isMobile, state),
              const SizedBox(height: 18),
              _buildProgramBanner(isMobile, state),
              const SizedBox(height: 18),
              _buildKpiGrid(isMobile, state),
              const SizedBox(height: 22),
            ],
            _buildTabBar(isMobile, state),
            SizedBox(height: isMobile ? 14 : 20),
            _buildActiveTabContent(isMobile, state),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }

  Future<void> _showCustomerFilterSheet({
    required List<String> tiers,
    required String selectedTier,
    required bool isLoading,
  }) async {
    String current = selectedTier;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.slidersHorizontal,
                          size: 18,
                          color: Color(0xFF14532D),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Filter Customers',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (current != 'All VIP Tiers')
                          TextButton(
                            onPressed: () {
                              setSheetState(() => current = 'All VIP Tiers');
                              ref
                                  .read(loyaltyStateProvider.notifier)
                                  .setTierFilter('All VIP Tiers');
                            },
                            child: const Text('Clear'),
                          ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    const Text(
                      'VIP TIER',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: tiers.map((t) {
                        final isSelected = t == current;
                        return ChoiceChip(
                          label: Text(t),
                          selected: isSelected,
                          selectedColor: const Color(0xFFECFDF5),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? const Color(0xFF14532D)
                                : const Color(0xFF334155),
                          ),
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFF14532D)
                                : const Color(0xFFE2E8F0),
                          ),
                          onSelected: (_) {
                            setSheetState(() => current = t);
                            ref
                                .read(loyaltyStateProvider.notifier)
                                .setTierFilter(t);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isLoading
                                ? null
                                : () {
                                    ref
                                        .read(loyaltyStateProvider.notifier)
                                        .loadCustomers();
                                    Navigator.of(ctx).pop();
                                  },
                            icon: const Icon(LucideIcons.refreshCw, size: 14),
                            label: const Text('Refresh'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF14532D),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text('Done'),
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
      },
    );
  }

  Widget _buildMobileHubCard(LoyaltyState state) {
    final stats = state.stats;
    final totalMembers = stats?.totalMembers ?? state.customers.length;
    final issued = stats?.totalPointsIssued ?? 0;
    final redeemed = stats?.totalPointsRedeemed ?? 0;

    final hasSettings = state.settings != null;
    final statusLabel = !hasSettings && state.isLoadingSettings
        ? 'Loading'
        : (!hasSettings
            ? 'Unavailable'
            : (_programActive ? 'Active' : 'Paused'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF14532D), Color(0xFF166534)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF14532D).withValues(alpha: 0.22),
                blurRadius: 14,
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
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      LucideIcons.award,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'LOYALTY & REWARDS HUB',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: !hasSettings
                        ? null
                        : () => setState(() => _programActive = !_programActive),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _programActive
                            ? const Color(0xFFDCFCE7)
                            : Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _programActive
                                  ? const Color(0xFF15803D)
                                  : Colors.white70,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: _programActive
                                  ? const Color(0xFF15803D)
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildHubKpiChip(
                    'MEMBERS',
                    state.isLoadingStats && stats == null
                        ? '—'
                        : formatIndianNumber(totalMembers),
                  ),
                  const SizedBox(width: 8),
                  _buildHubKpiChip(
                    'ISSUED',
                    state.isLoadingStats && stats == null
                        ? '—'
                        : '${formatCommaNumber(issued)} pts',
                  ),
                  const SizedBox(width: 8),
                  _buildHubKpiChip(
                    'LIABILITY',
                    state.isLoadingCustomers && state.customers.isEmpty
                        ? '—'
                        : formatLoyaltyCurrency(state.outstandingLiability),
                  ),
                ],
              ),
              if (redeemed > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Redeemed: ${formatCommaNumber(redeemed)} pts',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: OutlinedButton.icon(
                onPressed: state.isLoadingSettings ? null : _confirmResetReload,
                icon: const Icon(LucideIcons.rotateCcw, size: 14),
                label: const Text(
                  'Reset',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF334155),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: ElevatedButton.icon(
                onPressed: (state.isSavingSettings || state.settings == null)
                    ? null
                    : () => _saveCustomizations(state),
                icon: state.isSavingSettings
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(LucideIcons.check, size: 15),
                label: Text(
                  state.isSavingSettings ? 'Saving...' : 'Save Changes',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF14532D),
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shadowColor:
                      const Color(0xFF14532D).withValues(alpha: 0.35),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHubKpiChip(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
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
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.72),
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 13.5,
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

  Widget _buildHeader(bool isMobile, LoyaltyState state) {
    final hasSettings = state.settings != null;
    final badgeText = !hasSettings && state.isLoadingSettings
        ? '• Loading Status'
        : (!hasSettings
            ? '• Status Unavailable'
            : (_programActive ? '• Program Active' : '• Program Paused'));
    final badgeBg = !hasSettings
        ? const Color(0xFFF1F5F9)
        : (_programActive ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2));
    final badgeFg = !hasSettings
        ? const Color(0xFF475569)
        : (_programActive ? const Color(0xFF15803D) : const Color(0xFFB91C1C));

    final titleBlock = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: isMobile ? 42 : 48,
          height: isMobile ? 42 : 48,
          decoration: BoxDecoration(
            color: const Color(0xFF14532D),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(LucideIcons.award, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Loyalty Points & Rewards',
                    style: TextStyle(
                      fontSize: isMobile ? 19 : 24,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Configure points earning rules, redemption values, VIP membership tiers, and manage customer reward balances.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      ],
    );

    final resetBtn = OutlinedButton.icon(
      onPressed: state.isLoadingSettings ? null : _confirmResetReload,
      icon: const Icon(LucideIcons.refreshCw, size: 14),
      label: Text(
        isMobile ? 'Reset' : 'Reset Defaults',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF334155),
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 10 : 14,
          vertical: 11,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    final saveBtn = ElevatedButton.icon(
      onPressed: (state.isSavingSettings || state.settings == null)
          ? null
          : () => _saveCustomizations(state),
      icon: state.isSavingSettings
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : const Icon(LucideIcons.circleCheck, size: 14),
      label: Text(
        state.isSavingSettings
            ? 'Saving...'
            : (isMobile ? 'Save Changes' : 'Save All Customizations'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF14532D),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 12 : 16,
          vertical: 11,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    final Widget actionButtons = isMobile
        ? Row(
            children: [
              Expanded(flex: 2, child: resetBtn),
              const SizedBox(width: 8),
              Expanded(flex: 3, child: saveBtn),
            ],
          )
        : Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [resetBtn, saveBtn],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleBlock,
        const SizedBox(height: 14),
        actionButtons,
      ],
    );
  }

  Widget _buildProgramBanner(bool isMobile, LoyaltyState state) {
    final programName = _programNameCtrl.text.trim().isEmpty
        ? (state.settings?.customProgramName.isNotEmpty == true
            ? state.settings!.customProgramName
            : 'Not Configured')
        : _programNameCtrl.text.trim();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 18,
        vertical: isMobile ? 12 : 14,
      ),
      decoration: BoxDecoration(
        color: _programActive ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _programActive ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _programActive ? const Color(0xFFD1FAE5) : const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              LucideIcons.sparkles,
              size: 18,
              color: _programActive ? const Color(0xFF059669) : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Customer Loyalty Program: $programName',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _programActive
                      ? 'Points are actively earned on POS/Sales invoices and redeemable by customers.'
                      : 'Program is currently paused. Customers will not earn new points until reactivated.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _programActive ? const Color(0xFF047857) : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: state.settings == null
                ? null
                : () => setState(() => _programActive = !_programActive),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Active',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(width: 6),
                Checkbox(
                  value: _programActive,
                  activeColor: const Color(0xFF15803D),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  onChanged: state.settings == null
                      ? null
                      : (v) => setState(() => _programActive = v ?? false),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiGrid(bool isMobile, LoyaltyState state) {
    final stats = state.stats;
    final totalMembers = stats?.totalMembers ?? state.customers.length;
    final issued = stats?.totalPointsIssued ?? 0;
    final redeemed = stats?.totalPointsRedeemed ?? 0;

    final cards = [
      _KpiItem(
        title: 'ACTIVE MEMBERS',
        value: state.isLoadingStats && stats == null
            ? '—'
            : formatIndianNumber(totalMembers),
        subtitle: state.customers.isEmpty
            ? 'Enrolled loyalty members'
            : '${state.activeMembersCount} with positive balance (${state.customers.length} loaded)',
        subtitleColor: const Color(0xFF64748B),
        icon: LucideIcons.users,
        iconBg: const Color(0xFFECFDF5),
        iconColor: const Color(0xFF15803D),
      ),
      _KpiItem(
        title: 'TOTAL POINTS ISSUED',
        value: state.isLoadingStats && stats == null
            ? '—'
            : '${formatCommaNumber(issued)} pts',
        subtitle: 'Lifetime rewards granted',
        subtitleColor: const Color(0xFF16A34A),
        icon: LucideIcons.coins,
        iconBg: const Color(0xFFECFDF5),
        iconColor: const Color(0xFF15803D),
      ),
      _KpiItem(
        title: 'TOTAL POINTS REDEEMED',
        value: state.isLoadingStats && stats == null
            ? '—'
            : '${formatCommaNumber(redeemed)} pts',
        subtitle: 'Claimed on sales invoices',
        subtitleColor: const Color(0xFF64748B),
        icon: LucideIcons.receipt,
        iconBg: const Color(0xFFFEF3C7),
        iconColor: const Color(0xFFD97706),
      ),
      _KpiItem(
        title: 'OUTSTANDING POINTS LIABILITY',
        value: state.isLoadingCustomers && state.customers.isEmpty
            ? '—'
            : formatLoyaltyCurrency(state.outstandingLiability),
        subtitle: '${formatCommaNumber(state.totalActivePoints)} active points held',
        subtitleColor: const Color(0xFF64748B),
        icon: LucideIcons.crown,
        iconBg: const Color(0xFFEEF2FF),
        iconColor: const Color(0xFF6366F1),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= 980) {
          return Row(
            children: cards
                .map((c) => Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: c == cards.last ? 0 : 14),
                        child: _buildKpiCard(c),
                      ),
                    ))
                .toList(),
          );
        }
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: width >= 540 ? 2 : 1,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 124,
          ),
          itemBuilder: (_, idx) => _buildKpiCard(cards[idx]),
        );
      },
    );
  }

  Widget _buildKpiCard(_KpiItem item) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: item.iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(item.icon, size: 15, color: item.iconColor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            item.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: item.subtitleColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(bool isMobile, LoyaltyState state) {
    final tabs = [
      (label: 'Earning Rules', icon: LucideIcons.coins),
      (label: 'Redemption & Value', icon: LucideIcons.gift),
      (label: 'VIP Membership Tiers', icon: LucideIcons.crown),
      (label: 'Customer Balances (${state.customers.length})', icon: LucideIcons.users),
      (label: 'Transaction Audit Trail', icon: LucideIcons.layers),
      (label: 'Receipt & Display', icon: LucideIcons.settings),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: List.generate(tabs.length, (idx) {
          final tab = tabs[idx];
          final active = _activeTab == idx;
          return Padding(
            padding: EdgeInsets.only(right: idx == tabs.length - 1 ? 0 : 8),
            child: InkWell(
              onTap: () => setState(() => _activeTab = idx),
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 12 : 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFF14532D) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: active
                        ? const Color(0xFF14532D)
                        : const Color(0xFFE2E8F0),
                  ),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: const Color(0xFF14532D)
                                .withValues(alpha: 0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      tab.icon,
                      size: 14,
                      color: active ? Colors.white : const Color(0xFF475569),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tab.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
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

  Widget _buildActiveTabContent(bool isMobile, LoyaltyState state) {
    switch (_activeTab) {
      case 0:
        return _buildEarningRulesTab(isMobile, state);
      case 1:
        return _buildRedemptionTab(isMobile, state);
      case 2:
        return _buildVipTiersTab(isMobile, state);
      case 3:
        return _buildCustomerBalancesTab(isMobile, state);
      case 4:
        return _buildAuditTrailTab(isMobile, state);
      case 5:
        return _buildReceiptDisplayTab(isMobile, state);
      default:
        return _buildEarningRulesTab(isMobile, state);
    }
  }

  // ─── TAB 1: EARNING RULES ────────────────────────────────────────────────
  Widget _buildEarningRulesTab(bool isMobile, LoyaltyState state) {
    if (state.isLoadingSettings && state.settings == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.settingsError != null && state.settings == null) {
      return _buildErrorCard(
        state.settingsError!,
        onRetry: () => ref.read(loyaltyStateProvider.notifier).loadSettings(),
      );
    }

    final rate = _spendPerPoint;
    final samplePoints = rate > 0 ? (500 / rate) : 0.0;
    final samplePointsStr = samplePoints == samplePoints.roundToDouble()
        ? samplePoints.round().toString()
        : samplePoints.toStringAsFixed(2);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 680),
      child: Container(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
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
                Icon(LucideIcons.coins, size: 18, color: Color(0xFF15803D)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Base Points Earning Rate',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _fieldLabel('LOYALTY PROGRAM DISPLAY NAME'),
            TextField(
              controller: _programNameCtrl,
              decoration: _fieldDecoration(hint: 'Enter program name'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            _fieldLabel('AMOUNT TO SPEND TO EARN 1 POINT (₹)'),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  '₹',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                  ),
                ),
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _spendPerPointCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                    decoration: _fieldDecoration(),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const Text(
                  'spent = 1 Loyalty Point',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _fieldLabel('MINIMUM INVOICE SPEND TO QUALIFY (₹)'),
            TextField(
              controller: _minInvoiceSpendCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: _fieldDecoration(hint: '0'),
            ),
            const SizedBox(height: 6),
            const Text(
              'Orders below this amount won\'t generate points. Set to 0 to reward all orders.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Round down points (No decimals)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'e.g. Spending ₹150 with a ₹100 rate awards 1 point instead of 1.5.',
                          style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  Checkbox(
                    value: _roundDownPoints,
                    activeColor: const Color(0xFF15803D),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                    onChanged: (v) =>
                        setState(() => _roundDownPoints = v ?? true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(LucideIcons.sparkles, size: 14, color: Color(0xFF15803D)),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'LIVE CALCULATION PREVIEW',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'On a sample eligible spend of ₹500, the customer will earn:',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF065F46)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$samplePointsStr Points',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF065F46),
                    ),
                  ),
                  if (_enableTiers) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'VIP Tiers are enabled in backend program settings.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── TAB 2: REDEMPTION & VALUE ───────────────────────────────────────────
  Widget _buildRedemptionTab(bool isMobile, LoyaltyState state) {
    if (state.isLoadingSettings && state.settings == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.settingsError != null && state.settings == null) {
      return _buildErrorCard(
        state.settingsError!,
        onRetry: () => ref.read(loyaltyStateProvider.notifier).loadSettings(),
      );
    }

    final discount100 = 100 * _pointValue;

    final leftCard = Container(
      padding: EdgeInsets.all(isMobile ? 16 : 22),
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
              Icon(LucideIcons.banknote, size: 18, color: Color(0xFF15803D)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Point Monetary Valuation & Limits',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _fieldLabel('VALUE OF 1 LOYALTY POINT (₹)'),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '1 pt = ₹',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _pointValueCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  decoration: _fieldDecoration(),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const Text(
                'discount',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _fieldLabel('MINIMUM POINTS REQUIRED BEFORE REDEEMING'),
          TextField(
            controller: _minPointsRedeemCtrl,
            keyboardType: TextInputType.number,
            decoration: _fieldDecoration(),
          ),
          const SizedBox(height: 16),
          _fieldLabel('MAX CLAIM PERCENTAGE OF INVOICE TOTAL (%)'),
          Row(
            children: [
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _maxClaimPctCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  decoration: _fieldDecoration(),
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                '%',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _fieldLabel('MAXIMUM POINTS CAP PER ORDER'),
          TextField(
            controller: _maxPointsCapCtrl,
            keyboardType: TextInputType.number,
            decoration: _fieldDecoration(),
          ),
        ],
      ),
    );

    final expiryFromBackend = state.settings?.expiryPolicy;
    final activeExpiryValue =
        (expiryFromBackend != null && _expiryOptions.contains(expiryFromBackend))
            ? expiryFromBackend
            : _expiryPolicy;
    final perPointDisplay = _pointValueCtrl.text.trim().isEmpty
        ? _pointValue.toString()
        : _pointValueCtrl.text.trim();

    final rightCard = Container(
      padding: EdgeInsets.all(isMobile ? 16 : 22),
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
              Icon(LucideIcons.calendar, size: 18, color: Color(0xFF475569)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Points Expiry Policy',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _fieldLabel('POINTS VALIDITY DURATION'),
          DropdownButtonFormField<String>(
            value: activeExpiryValue,
            isExpanded: true,
            decoration: _fieldDecoration(),
            items: _expiryOptions
                .map(
                  (e) => DropdownMenuItem(
                    value: e,
                    child: Text(e, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _expiryPolicy = v);
            },
          ),
          const SizedBox(height: 6),
          const Text(
            'Unused points will automatically retire after this validity duration.',
            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(LucideIcons.sparkles, size: 14, color: Color(0xFF1D4ED8)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'REDEMPTION VALUE PREVIEW',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                RichText(
                  text: const TextSpan(
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF1E3A8A)),
                    children: [
                      TextSpan(text: 'If a customer redeems '),
                      TextSpan(
                        text: '100 points',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(text: ', their bill discount is:'),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  formatLoyaltyCurrency(discount100),
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '(At ₹$perPointDisplay per point)',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF2563EB)),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isMobile) {
      return Column(
        children: [
          leftCard,
          const SizedBox(height: 14),
          rightCard,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: leftCard),
        const SizedBox(width: 18),
        Expanded(child: rightCard),
      ],
    );
  }

  // ─── TAB 3: VIP MEMBERSHIP TIERS ─────────────────────────────────────────
  Widget _buildVipTiersTab(bool isMobile, LoyaltyState state) {
    final backendTiers = state.settings?.tiers ?? const [];
    final displayTiers = backendTiers.isNotEmpty
        ? backendTiers
        : const [
            LoyaltyTierModel(
              id: 'bronze',
              name: 'Bronze Club',
              minLifetimeSpend: 0,
              multiplier: 1,
              perks: 'Standard earning rate (1x), Birthday bonus',
            ),
            LoyaltyTierModel(
              id: 'silver',
              name: 'Silver Star',
              minLifetimeSpend: 5000,
              multiplier: 1.25,
              perks: '1.25x Points multiplier + Early access to seasonal sales',
            ),
            LoyaltyTierModel(
              id: 'gold',
              name: 'Gold Premier',
              minLifetimeSpend: 15000,
              multiplier: 1.5,
              perks: '1.5x Points multiplier + Priority express service',
            ),
            LoyaltyTierModel(
              id: 'platinum',
              name: 'Platinum Elite',
              minLifetimeSpend: 50000,
              multiplier: 2,
              perks: '2x Points on all purchases + Dedicated VIP manager',
            ),
          ];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 22),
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
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.crown, size: 17, color: Color(0xFF4F46E5)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'VIP Membership Tier Customization',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Customers automatically level up based on lifetime spending, unlocking point multipliers and exclusive perks.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Tiers Enabled',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 6),
                  Switch(
                    value: _enableTiers,
                    activeColor: const Color(0xFF15803D),
                    onChanged: state.settings == null
                        ? null
                        : (v) => setState(() => _enableTiers = v),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: _enableTiers
                  ? const Color(0xFFECFDF5)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _enableTiers
                    ? const Color(0xFFA7F3D0)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _enableTiers ? LucideIcons.circleCheck : LucideIcons.pauseCircle,
                  size: 16,
                  color: _enableTiers
                      ? const Color(0xFF15803D)
                      : const Color(0xFF64748B),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _enableTiers
                        ? 'VIP Membership Tiers are Active: Customers qualify for tiers based on lifetime spending and receive bonus points multipliers (1x to 2x) at checkout.'
                        : 'VIP Membership Tiers are currently paused. Enable and save to activate tier multipliers.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _enableTiers
                          ? const Color(0xFF15803D)
                          : const Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 900
                  ? 3
                  : (constraints.maxWidth >= 560 ? 2 : 1);
              final cardWidth = cols == 1
                  ? constraints.maxWidth
                  : (constraints.maxWidth - (14.0 * (cols - 1))) / cols;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: displayTiers.map((t) {
                  final multStr = t.multiplier == t.multiplier.roundToDouble()
                      ? t.multiplier.round().toString()
                      : t.multiplier.toString();
                  final lower = t.name.toLowerCase();
                  final multColor = lower.contains('plat')
                      ? const Color(0xFF4F46E5)
                      : lower.contains('gold')
                          ? const Color(0xFFCA8A04)
                          : lower.contains('silver')
                              ? const Color(0xFF475569)
                              : const Color(0xFFD97706);

                  return SizedBox(
                    width: cardWidth,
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
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(child: _tierBadge(t.name)),
                              const SizedBox(width: 8),
                              Text(
                                '${multStr}x Multiplier',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: multColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _fieldLabel('TIER NAME'),
                          TextFormField(
                            initialValue: t.name,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: _fieldDecoration(),
                          ),
                          const SizedBox(height: 12),
                          _fieldLabel('MIN LIFETIME SPEND (₹)'),
                          TextFormField(
                            initialValue: t.minLifetimeSpend ==
                                    t.minLifetimeSpend.roundToDouble()
                                ? t.minLifetimeSpend.round().toString()
                                : t.minLifetimeSpend.toString(),
                            keyboardType: TextInputType.number,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: _fieldDecoration(),
                          ),
                          const SizedBox(height: 12),
                          _fieldLabel('POINTS MULTIPLIER (E.G. 1.25X)'),
                          TextFormField(
                            initialValue: multStr,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: _fieldDecoration(),
                          ),
                          const SizedBox(height: 12),
                          _fieldLabel('PERKS & PRIVILEGES'),
                          TextFormField(
                            initialValue: t.perks,
                            style: const TextStyle(fontSize: 12),
                            decoration: _fieldDecoration(),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  // ─── TAB 4: CUSTOMER BALANCES ────────────────────────────────────────────
  Widget _buildCustomerBalancesTab(bool isMobile, LoyaltyState state) {
    final filtered = state.filteredCustomers;
    final tiers = state.availableTiers;
    final selectedTier = tiers.contains(state.selectedTierFilter)
        ? state.selectedTierFilter
        : 'All VIP Tiers';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 14 : 22),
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
            runSpacing: 12,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.users, size: 17, color: Color(0xFF15803D)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Enrolled Customer Balances',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3),
                  Text(
                    'View live customer loyalty balances and credit or debit reward points manually with an audit record.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              if (isMobile)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customerSearchCtrl,
                        decoration: _fieldDecoration(hint: 'Search by name, phone...').copyWith(
                          prefixIcon: const Icon(LucideIcons.search, size: 15, color: Color(0xFF94A3B8)),
                        ),
                        onChanged: (v) =>
                            ref.read(loyaltyStateProvider.notifier).setCustomerSearch(v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => _showCustomerFilterSheet(
                        tiers: tiers,
                        selectedTier: selectedTier,
                        isLoading: state.isLoadingCustomers,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: selectedTier != 'All VIP Tiers'
                              ? const Color(0xFFECFDF5)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selectedTier != 'All VIP Tiers'
                                ? const Color(0xFF14532D)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.slidersHorizontal,
                              size: 16,
                              color: selectedTier != 'All VIP Tiers'
                                  ? const Color(0xFF14532D)
                                  : const Color(0xFF334155),
                            ),
                            if (selectedTier != 'All VIP Tiers') ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF14532D),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  '1',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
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
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _customerSearchCtrl,
                        decoration: _fieldDecoration(hint: 'Search by name, phone...').copyWith(
                          prefixIcon: const Icon(LucideIcons.search, size: 15, color: Color(0xFF94A3B8)),
                        ),
                        onChanged: (v) =>
                            ref.read(loyaltyStateProvider.notifier).setCustomerSearch(v),
                      ),
                    ),
                    SizedBox(
                      width: 155,
                      child: DropdownButtonFormField<String>(
                        value: selectedTier,
                        isExpanded: true,
                        decoration: _fieldDecoration(),
                        items: tiers
                            .map((t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(t, overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            ref.read(loyaltyStateProvider.notifier).setTierFilter(v);
                          }
                        },
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: state.isLoadingCustomers
                          ? null
                          : () => ref.read(loyaltyStateProvider.notifier).loadCustomers(),
                      icon: const Icon(LucideIcons.refreshCw, size: 13),
                      label: const Text(
                        'Refresh',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0F172A),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (state.isLoadingCustomers && state.customers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.customersError != null && state.customers.isEmpty)
            _buildErrorCard(
              state.customersError!,
              onRetry: () => ref.read(loyaltyStateProvider.notifier).loadCustomers(),
            )
          else if (filtered.isEmpty)
            _buildEmptyCard(
              icon: LucideIcons.users,
              title: 'No Loyalty Customers Found',
              message: state.customers.isEmpty
                  ? 'No enrolled customers returned by GET /loyalty/customers.'
                  : 'No customers match your current search or VIP tier filter.',
            )
          else if (isMobile)
            ...filtered.map((c) => _buildMobileCustomerCard(c))
          else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                border: Border(
                  top: BorderSide(color: Color(0xFFE2E8F0)),
                  bottom: BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
              child: const Row(
                children: [
                  Expanded(flex: 3, child: Text('CUSTOMER', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                  Expanded(flex: 2, child: Text('PHONE / CONTACT', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                  Expanded(flex: 2, child: Text('VIP TIER', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                  Expanded(flex: 2, child: Text('LIFETIME SPEND', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                  Expanded(flex: 2, child: Text('POINTS BALANCE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                  Expanded(flex: 2, child: Text('CURRENCY VALUE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                  SizedBox(width: 118, child: Align(alignment: Alignment.centerRight, child: Text('ACTIONS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))))),
                ],
              ),
            ),
            ...filtered.map((c) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            if (c.email.isNotEmpty)
                              Text(
                                c.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          c.phone.isEmpty ? '—' : c.phone,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF334155)),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _tierBadge(
                            c.tier.isEmpty ? 'Standard' : c.tier,
                            bgHex: c.tierBadgeBgHex,
                            fgHex: c.tierBadgeTextHex,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          c.lifetimeSpend != null
                              ? formatLoyaltyCurrency(c.lifetimeSpend!, decimals: false)
                              : (c.lifetimePoints > 0
                                  ? '${formatIndianNumber(c.lifetimePoints)} pts'
                                  : '—'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          '${formatIndianNumber(c.pointsBalance)} pts',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          formatLoyaltyCurrency(c.currencyValue(_pointValue)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 118,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                AdjustLoyaltyPointsDialog.show(context, customer: c),
                            icon: const Icon(LucideIcons.slidersHorizontal, size: 12),
                            label: const Text(
                              'Adjust Points',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0F172A),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileCustomerCard(LoyaltyCustomerModel c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
            children: [
              Expanded(
                child: Text(
                  c.name,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ),
              _tierBadge(
                c.tier.isEmpty ? 'Standard' : c.tier,
                bgHex: c.tierBadgeBgHex,
                fgHex: c.tierBadgeTextHex,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${c.phone.isEmpty ? 'No phone' : c.phone} • ${c.lifetimeSpend != null ? 'Spend: ${formatLoyaltyCurrency(c.lifetimeSpend!, decimals: false)}' : 'Lifetime: ${formatIndianNumber(c.lifetimePoints)} pts'}',
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${formatIndianNumber(c.pointsBalance)} pts',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: Color(0xFF15803D),
                      ),
                    ),
                    Text(
                      formatLoyaltyCurrency(c.currencyValue(_pointValue)),
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    AdjustLoyaltyPointsDialog.show(context, customer: c),
                icon: const Icon(LucideIcons.slidersHorizontal, size: 12),
                label: const Text('Adjust Points', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color? _parseHexColor(String hex) {
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length != 6) return null;
    final val = int.tryParse('FF$cleaned', radix: 16);
    return val != null ? Color(val) : null;
  }

  Widget _tierBadge(
    String tierLabel, {
    String bgHex = '',
    String fgHex = '',
  }) {
    final parsedBg = _parseHexColor(bgHex);
    final parsedFg = _parseHexColor(fgHex);
    final lower = tierLabel.toLowerCase();
    final isPlat = lower.contains('plat');
    final isGold = lower.contains('gold');
    final isSilver = lower.contains('silver');
    final bg = parsedBg ??
        (isPlat
            ? const Color(0xFFEEF2FF)
            : isGold
                ? const Color(0xFFFEF9C3)
                : isSilver
                    ? const Color(0xFFF1F5F9)
                    : const Color(0xFFFEF3C7));
    final fg = parsedFg ??
        (isPlat
            ? const Color(0xFF4F46E5)
            : isGold
                ? const Color(0xFFA16207)
                : isSilver
                    ? const Color(0xFF334155)
                    : const Color(0xFFB45309));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        tierLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  // ─── TAB 5: TRANSACTION AUDIT TRAIL ──────────────────────────────────────
  Widget _buildAuditTrailTab(bool isMobile, LoyaltyState state) {
    final txs = state.transactions;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 14 : 22),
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
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.layers, size: 17, color: Color(0xFF15803D)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Loyalty Transactions Audit Log',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Detailed history of points earned from invoices, redeemed discounts, and manual merchant credits/debits.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              if (isMobile)
                Row(
                  children: [
                    if (state.customers.isNotEmpty) ...[
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          value: state.customers.any(
                                  (c) => c.customerId == state.selectedTransactionCustomerId)
                              ? state.selectedTransactionCustomerId
                              : null,
                          isExpanded: true,
                          decoration: _fieldDecoration(),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('All Customers', overflow: TextOverflow.ellipsis),
                            ),
                            ...state.customers.map(
                              (c) => DropdownMenuItem<String?>(
                                value: c.customerId,
                                child: Text(c.name, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                          onChanged: (cid) => ref
                              .read(loyaltyStateProvider.notifier)
                              .setTransactionCustomerFilter(cid),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    OutlinedButton.icon(
                      onPressed: state.isLoadingTransactions
                          ? null
                          : () => ref.read(loyaltyStateProvider.notifier).loadTransactions(),
                      icon: const Icon(LucideIcons.refreshCw, size: 13),
                      label: const Text(
                        'Refresh',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0F172A),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (state.customers.isNotEmpty)
                      SizedBox(
                        width: 190,
                        child: DropdownButtonFormField<String?>(
                          value: state.customers.any(
                                  (c) => c.customerId == state.selectedTransactionCustomerId)
                              ? state.selectedTransactionCustomerId
                              : null,
                          isExpanded: true,
                          decoration: _fieldDecoration(),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('All Customers', overflow: TextOverflow.ellipsis),
                            ),
                            ...state.customers.map(
                              (c) => DropdownMenuItem<String?>(
                                value: c.customerId,
                                child: Text(c.name, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                          onChanged: (cid) => ref
                              .read(loyaltyStateProvider.notifier)
                              .setTransactionCustomerFilter(cid),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: state.isLoadingTransactions
                          ? null
                          : () => ref.read(loyaltyStateProvider.notifier).loadTransactions(),
                      icon: const Icon(LucideIcons.refreshCw, size: 13),
                      label: const Text(
                        'Refresh Log',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0F172A),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (state.isLoadingTransactions && txs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.transactionsError != null && txs.isEmpty)
            _buildErrorCard(
              state.transactionsError!,
              onRetry: () => ref.read(loyaltyStateProvider.notifier).loadTransactions(),
            )
          else if (txs.isEmpty)
            _buildEmptyCard(
              icon: LucideIcons.layers,
              title: 'No Loyalty Transactions Yet',
              message: 'No audit transactions returned by GET /loyalty/transactions.',
            )
          else ...[
            if (!isMobile)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  border: Border(
                    top: BorderSide(color: Color(0xFFE2E8F0)),
                    bottom: BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
                child: const Row(
                  children: [
                    Expanded(flex: 2, child: Text('DATE & TIME', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text('CUSTOMER', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text('TYPE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text('POINTS DELTA', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                    Expanded(flex: 1, child: Text('BALANCE AFTER', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text('REFERENCE / REASON', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)))),
                  ],
                ),
              ),
            ...txs.map((tx) {
              final isNeg = tx.isDebitOrRedeem;
              final delta = tx.signedPointsDelta;
              final deltaText = '${delta > 0 ? '+$delta' : '$delta'} pts';
              final refText = tx.reference.isNotEmpty
                  ? tx.reference
                  : (tx.reason.isNotEmpty ? tx.reason : '—');
              final balText = tx.balanceAfter != null ? '${tx.balanceAfter} pts' : '—';

              if (isMobile) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isNeg
                              ? const Color(0xFFFEE2E2)
                              : const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          isNeg
                              ? LucideIcons.arrowUpRight
                              : LucideIcons.arrowDownLeft,
                          size: 16,
                          color: isNeg
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF15803D),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tx.customerName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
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
                                    color: isNeg
                                        ? const Color(0xFFFEE2E2)
                                        : const Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    deltaText,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: isNeg
                                          ? const Color(0xFFDC2626)
                                          : const Color(0xFF15803D),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Text(
                                    tx.displayTypeLabel,
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                Text(
                                  tx.formattedDateTime,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                            if (refText != '—' || balText != '—') ...[
                              const SizedBox(height: 5),
                              Text(
                                [
                                  if (refText != '—') refText,
                                  if (balText != '—') 'Bal: $balText',
                                ].join(' • '),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                ),
                child: Row(
                  children: [
                    Expanded(flex: 2, child: Text(tx.formattedDateTime, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text(tx.customerName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)))),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isNeg ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            tx.displayTypeLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isNeg ? const Color(0xFFB91C1C) : const Color(0xFF15803D),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        deltaText,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isNeg ? const Color(0xFFDC2626) : const Color(0xFF15803D),
                        ),
                      ),
                    ),
                    Expanded(flex: 1, child: Text(balText, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text(refText, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // ─── TAB 6: RECEIPT & DISPLAY ────────────────────────────────────────────
  Widget _buildReceiptDisplayTab(bool isMobile, LoyaltyState state) {
    final s = state.settings;
    final hasReceiptFlags = s?.supportsReceiptFlags ?? false;
    final hasSmsFlags = s?.supportsSmsAlerts ?? false;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 660),
      child: Container(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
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
                Icon(LucideIcons.settings, size: 18, color: Color(0xFF475569)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Thermal Receipt & Notification Customization',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _receiptToggleRow(
              title: 'Print Customer Points Balance on Receipts',
              subtitle:
                  'Displays total available reward points on printed POS & Billing receipts.',
              value: _printBalanceOnReceipt,
              onChanged: (v) => setState(() => _printBalanceOnReceipt = v),
            ),
            const SizedBox(height: 10),
            _receiptToggleRow(
              title: 'Print Points Earned on this Invoice',
              subtitle:
                  'Highlights the exact reward points gained from the current purchase.',
              value: _printEarnedOnInvoice,
              onChanged: (v) => setState(() => _printEarnedOnInvoice = v),
            ),
            const SizedBox(height: 10),
            _receiptToggleRow(
              title: 'SMS / WhatsApp Points Update Alerts',
              subtitle:
                  'Send automatic notification to customer when points are earned or redeemed.',
              value: _smsWhatsAppAlerts,
              onChanged: (v) => setState(() => _smsWhatsAppAlerts = v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _receiptToggleRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Checkbox(
              value: value,
              activeColor: const Color(0xFF15803D),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              onChanged: (v) => onChanged(v ?? false),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard(String msg, {required VoidCallback onRetry}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        children: [
          const Icon(LucideIcons.circleAlert, color: Color(0xFFDC2626), size: 26),
          const SizedBox(height: 8),
          Text(
            msg,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF991B1B), fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 14),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCard({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: const Color(0xFF94A3B8)),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: Color(0xFF475569),
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );
  }
}

class _KpiItem {
  final String title;
  final String value;
  final String subtitle;
  final Color subtitleColor;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  const _KpiItem({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.subtitleColor,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });
}

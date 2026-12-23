import '../../subscription/models/subscription_limits.dart';
import '../../subscription/providers/subscription_provider.dart';
import '../../subscription/widgets/subscription_access_ui.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../data/account_provider.dart';
import '../../../widgets/app_ui_kit.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../marketing/models/marketing_models.dart';
import '../marketing/providers/marketing_state_provider.dart';
import '../marketing/services/marketing_api_service.dart';
import '../widgets/compose_email_campaign_dialog.dart';
import '../widgets/marketing_dialogs.dart';

class _MarketingTab {
  final String label;
  final IconData icon;
  const _MarketingTab(this.label, this.icon);
}

class MarketingPage extends ConsumerStatefulWidget {
  const MarketingPage({super.key});

  @override
  ConsumerState<MarketingPage> createState() => _MarketingPageState();
}

class _MarketingPageState extends ConsumerState<MarketingPage> {
  int _activeTab = 0;
  String _templateFilter = 'All';
  String _campaignFilter = 'All';
  String _searchQuery = '';
  Timer? _searchDebounce;
  final TextEditingController _campaignSearchController =
      TextEditingController();

  static const List<_MarketingTab> _tabs = [
    _MarketingTab('All Campaigns', LucideIcons.flag),
    _MarketingTab('Message Templates', LucideIcons.messageSquare),
    _MarketingTab('Trigger Automations', LucideIcons.settings),
    _MarketingTab('Advanced ROI Reports', LucideIcons.barChart2),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(marketingStateProvider.notifier).loadAll();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _campaignSearchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      setState(() => _searchQuery = value.trim().toLowerCase());
    });
  }

  static const List<MarketingTemplateModel> _builtInVerifiedTemplates = [
    MarketingTemplateModel(
      id: 'verified-1',
      name: 'Festival Discount Newsletter',
      subject: 'Celebrate Diwali/New Year with 20% OFF!',
      body:
          'Hi {name}, celebrate Diwali/New Year with 20% OFF using code FEST20. Valid till Monday!',
      channel: 'email',
      category: 'Festival Offer',
      isVerified: true,
    ),
    MarketingTemplateModel(
      id: 'verified-2',
      name: 'Abandoned Cart Recovery',
      subject: 'You left something behind! Get 5% OFF',
      body:
          'Hey {name}, you left something behind! Complete your order now and get 5% additional discount. Code: CART5',
      channel: 'email',
      category: 'Automation',
      isVerified: true,
    ),
    MarketingTemplateModel(
      id: 'verified-3',
      name: 'Product Launch Newsletter',
      subject: 'Introducing Our New Laptop Line Up',
      body:
          'Dear {name}, we are thrilled to introduce our new laptop line up. Enjoy exclusive wholesale pre-booking pricing inside.',
      channel: 'email',
      category: 'Promotional',
      isVerified: true,
    ),
    MarketingTemplateModel(
      id: 'verified-4',
      name: 'Birthday Gift Email',
      subject: 'Happy Birthday {name}! Grab 15% OFF',
      body:
          'Happy Birthday {name}! Grab 15% OFF on your special day using code BDAY15.',
      channel: 'email',
      category: 'Birthday',
      isVerified: true,
    ),
    MarketingTemplateModel(
      id: 'verified-5',
      name: 'Quick Feedback Survey',
      subject: 'How was your shopping experience?',
      body:
          'Hi {name}, how was your shopping experience? Rate us to earn 50 reward points instantly!',
      channel: 'email',
      category: 'Engagement',
      isVerified: true,
    ),
  ];

  List<MarketingTemplateModel> _mergedTemplates(
    List<MarketingTemplateModel> backendTemplates,
  ) {
    final existingNames =
        backendTemplates.map((t) => t.name.trim().toLowerCase()).toSet();
    return [
      ..._builtInVerifiedTemplates.where(
        (t) => !existingNames.contains(t.name.trim().toLowerCase()),
      ),
      ...backendTemplates,
    ];
  }

  // ── API-BACKED ACTIONS ──
  Future<void> _openComposeDialog({
    MarketingCampaignModel? initialCampaign,
    String? initialSubject,
    String? initialBody,
    String? initialCampaignName,
  }) async {
    final templates =
        _mergedTemplates(ref.read(marketingStateProvider).templates.data);
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => ComposeEmailCampaignDialog(
        templates: templates,
        initialCampaign: initialCampaign,
        initialSubject: initialSubject,
        initialBody: initialBody,
        initialCampaignName: initialCampaignName,
      ),
    );
    if (payload == null || !mounted) return;
    final notifier = ref.read(marketingStateProvider.notifier);
    try {
      if (initialCampaign != null) {
        await notifier.updateCampaign(initialCampaign.id, payload);
        if (!mounted) return;
        AppSnackbar.show(
          context,
          'Campaign "${payload['name']}" updated.',
          type: SnackType.success,
        );
      } else {
        await notifier.createCampaign(payload);
        if (!mounted) return;
        setState(() => _activeTab = 0);
        AppSnackbar.show(
          context,
          'Campaign "${payload['name']}" created.',
          type: SnackType.success,
        );
      }
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    }
  }

  Future<void> _launchCampaign(MarketingCampaignModel cmp) async {
    if (!cmp.isEligibleForLaunch) {
      AppSnackbar.show(
        context,
        'Campaign "${cmp.name}" (${cmp.status}) is not eligible for launch.',
        type: SnackType.warning,
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Launch Campaign?',
        message:
            'Launch "${cmp.name}" now? This will dispatch real messages to the target audience (${cmp.targetAudience}).',
        confirmLabel: 'Launch Campaign',
        confirmColor: const Color(0xFF166534),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(subscriptionAccessProvider).consume(
        BusinessQuota.marketingDispatches,
        () => ref.read(marketingStateProvider.notifier).launchCampaign(cmp.id),
      );
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Campaign "${cmp.name}" launched.',
        type: SnackType.success,
      );
    } on SubscriptionLimitException catch (error) {
      if (mounted) await showSubscriptionLimit(context, error);
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    } catch (_) {
      if (mounted) AppSnackbar.show(context, 'Could not complete dispatch.', type: SnackType.error);
    }
  }

  Future<void> _deleteCampaign(MarketingCampaignModel cmp) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Delete Campaign?',
        message: 'Delete campaign "${cmp.name}" (#${cmp.id}) permanently?',
        confirmLabel: 'Delete',
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(marketingStateProvider.notifier).deleteCampaign(cmp.id);
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Deleted campaign "${cmp.name}".',
        type: SnackType.info,
      );
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    }
  }

  Future<void> _openBulkEmailDialog() async {
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const BulkEmailDialog(),
    );
    if (payload == null || !mounted) return;
    final recipients = payload['recipients'] as List<String>;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Confirm Bulk Email Dispatch',
        message:
            'Send email "${payload['subject']}" to ${recipients.length} verified recipient(s)?',
        confirmLabel: 'Send Now',
        confirmColor: const Color(0xFF166534),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final result =
          await ref.read(subscriptionAccessProvider).consume(
        BusinessQuota.marketingDispatches,
        () => ref.read(marketingStateProvider.notifier).sendBulkEmail(payload),
      );
      if (!mounted) return;
      final suffix = result.failed > 0 ? ' (${result.failed} failed)' : '';
      AppSnackbar.show(
        context,
        'Bulk email dispatched: ${result.sent} sent$suffix.',
        type: result.failed > 0 ? SnackType.warning : SnackType.success,
      );
    } on SubscriptionLimitException catch (error) {
      if (mounted) await showSubscriptionLimit(context, error);
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    } catch (_) {
      if (mounted) AppSnackbar.show(context, 'Could not complete dispatch.', type: SnackType.error);
    }
  }

  Future<void> _openTemplateDialog({MarketingTemplateModel? existing}) async {
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => CustomTemplateDialog(initialTemplate: existing),
    );
    if (payload == null || !mounted) return;
    final notifier = ref.read(marketingStateProvider.notifier);
    try {
      if (existing != null) {
        await notifier.updateTemplate(existing.id, payload);
        if (!mounted) return;
        AppSnackbar.show(
          context,
          'Template "${payload['name']}" updated.',
          type: SnackType.success,
        );
      } else {
        await notifier.createTemplate(payload);
        if (!mounted) return;
        AppSnackbar.show(
          context,
          'Template "${payload['name']}" created.',
          type: SnackType.success,
        );
      }
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    }
  }

  Future<void> _deleteTemplate(MarketingTemplateModel tpl) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Delete Template?',
        message: 'Delete template "${tpl.name}" (#${tpl.id})?',
        confirmLabel: 'Delete',
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(marketingStateProvider.notifier).deleteTemplate(tpl.id);
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Deleted template "${tpl.name}".',
        type: SnackType.info,
      );
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    }
  }

  Future<void> _openTriggerDialog({MarketingAutomationModel? existing}) async {
    final templates =
        _mergedTemplates(ref.read(marketingStateProvider).templates.data);
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => TriggerAutomationDialog(
        templates: templates,
        initialTrigger: existing,
      ),
    );
    if (payload == null || !mounted) return;
    final notifier = ref.read(marketingStateProvider.notifier);
    try {
      final eventLabel = payload['event_name'] ?? payload['name'];
      if (existing != null) {
        await notifier.updateAutomation(existing.id, payload);
        if (!mounted) return;
        AppSnackbar.show(
          context,
          'Automation "$eventLabel" updated.',
          type: SnackType.success,
        );
      } else {
        await notifier.createAutomation(payload);
        if (!mounted) return;
        AppSnackbar.show(
          context,
          'Automation "$eventLabel" created.',
          type: SnackType.success,
        );
      }
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    }
  }

  Future<void> _toggleAutomation(MarketingAutomationModel aut) async {
    try {
      await ref.read(marketingStateProvider.notifier).toggleAutomation(aut.id);
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Updated status for "${aut.name}".',
        type: SnackType.info,
      );
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    }
  }

  Future<void> _runTrigger(MarketingAutomationModel aut) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Run Trigger "${aut.name}"?',
        message:
            'Running "${aut.name}" may dispatch actual messages to eligible customers for event "${aut.triggerEvent}". Continue?',
        confirmLabel: 'Confirm',
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(subscriptionAccessProvider).consume(
        BusinessQuota.marketingDispatches,
        () => ref.read(marketingStateProvider.notifier).triggerAutomation(aut.id),
      );
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Executed trigger "${aut.name}".',
        type: SnackType.success,
      );
    } on SubscriptionLimitException catch (error) {
      if (mounted) await showSubscriptionLimit(context, error);
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    } catch (_) {
      if (mounted) AppSnackbar.show(context, 'Could not complete dispatch.', type: SnackType.error);
    }
  }

  Future<void> _deleteAutomation(MarketingAutomationModel aut) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Delete Automation?',
        message:
            'Remove automation "${aut.name}"? This action cannot be undone.',
        confirmLabel: 'Delete',
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(marketingStateProvider.notifier).deleteAutomation(aut.id);
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Deleted automation "${aut.name}".',
        type: SnackType.info,
      );
    } on MarketingApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      activeAccountProvider.select((a) => a.email.trim().toLowerCase()),
      (prev, next) {
        if (prev != next) {
          final branch = ref.read(selectedShowroomScopeProvider);
          ref.read(marketingStateProvider.notifier).resetForContext(
                accountKey: next,
                branchScope: branch,
              );
          ref.read(marketingStateProvider.notifier).loadAll();
        }
      },
    );

    ref.listen<String>(selectedShowroomScopeProvider, (prev, next) {
      if (prev != next) {
        final email =
            ref.read(activeAccountProvider).email.trim().toLowerCase();
        ref.read(marketingStateProvider.notifier).resetForContext(
              accountKey: email,
              branchScope: next,
            );
        ref.read(marketingStateProvider.notifier).loadAll();
      }
    });

    final state = ref.watch(marketingStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;
    final horizontalPad = isMobile ? 14.0 : 24.0;

    return Scaffold(
      backgroundColor: isMobile ? const Color(0xFFF8F9FB) : const Color(0xFFF8FAFC),
      floatingActionButton: isMobile
          ? Padding(
              padding: const EdgeInsets.only(bottom: 84),
              child: FloatingActionButton.extended(
                onPressed: () => _openComposeDialog(),
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                elevation: 4,
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text(
                  'Create Campaign',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            )
          : null,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              isMobile ? 12 : 20,
              horizontalPad,
              isMobile ? 10 : 18,
            ),
            sliver: SliverToBoxAdapter(
              child: isMobile
                  ? _buildMobileHeroSummary(state)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPageHeader(isMobile),
                        const SizedBox(height: 18),
                        _buildKpiRow(screenWidth, state),
                      ],
                    ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyTabNavDelegate(
              height: isMobile ? 42 : 48,
              child: Container(
                color: const Color(0xFFF8FAFC),
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: 2,
                ),
                child: _buildUnderlineTabs(isMobile),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              14,
              horizontalPad,
              isMobile ? 160 : 40,
            ),
            sliver: SliverToBoxAdapter(
              child: _buildActiveTabBody(screenWidth, isMobile, state),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileHeroSummary(MarketingState state) {
    final sentCampaigns = state.campaigns.data
        .where((c) =>
            c.campaignStatus.trim().toLowerCase() == 'sent' || c.sentCount > 0)
        .toList();
    final double? campaignAvgRoi = sentCampaigns.isNotEmpty
        ? sentCampaigns.fold<double>(0, (s, c) => s + c.roiPercentage) /
            sentCampaigns.length
        : null;
    final roi = campaignAvgRoi ?? state.roiAnalytics.data.effectiveRoiPercent;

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
                        LucideIcons.megaphone,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'EMAIL CAMPAIGNS & ENGAGEMENT',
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
                      'LIVE CAMPAIGNS',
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
                _buildHeroKpiChip('Total Sent', '${state.totalSentCount}', LucideIcons.send),
                const SizedBox(width: 6),
                _buildHeroKpiChip('ROI', roi != null ? '${roi.round()}%' : '—', LucideIcons.trendingUp),
                const SizedBox(width: 6),
                _buildHeroKpiChip('Automations', '${state.activeAutomationsCount} Active', LucideIcons.clock),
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

  Widget _buildPageHeader(bool isMobile) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: isMobile ? 38 : 42,
          height: isMobile ? 38 : 42,
          decoration: BoxDecoration(
            color: const Color(0xFF166534),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            LucideIcons.megaphone,
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Email Campaigns & Engagement',
            style: TextStyle(
              fontSize: isMobile ? 19 : 22,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
              letterSpacing: -0.4,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (!isMobile) ...[
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: _openBulkEmailDialog,
            icon: const Icon(LucideIcons.send, size: 14),
            label: const Text(
              'Bulk Email',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF166534),
              side: const BorderSide(color: Color(0xFFBBF7D0)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton.icon(
            onPressed: () => _openComposeDialog(),
            icon: const Icon(LucideIcons.plus, size: 15),
            label: const Text(
              'Create Email Campaign',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildKpiRow(double screenWidth, MarketingState state) {
    final sentCampaigns = state.campaigns.data
        .where((c) =>
            c.campaignStatus.trim().toLowerCase() == 'sent' || c.sentCount > 0)
        .toList();
    final double? campaignAvgRoi = sentCampaigns.isNotEmpty
        ? sentCampaigns.fold<double>(0, (s, c) => s + c.roiPercentage) /
            sentCampaigns.length
        : null;
    final roi = campaignAvgRoi ?? state.roiAnalytics.data.effectiveRoiPercent;

    final double? campaignConvRate = sentCampaigns.isNotEmpty
        ? sentCampaigns.fold<double>(0, (s, c) => s + c.leadConversionRate) /
            sentCampaigns.length
        : null;
    final convRate =
        campaignConvRate ?? state.roiAnalytics.data.effectiveConversionRate;

    final cards = [
      _KpiData(
        label: 'TOTAL SENT',
        value: state.campaigns.isLoading && state.campaigns.data.isEmpty
            ? '—'
            : '${state.totalSentCount}',
        icon: LucideIcons.send,
        iconColor: const Color(0xFF16A34A),
        iconBg: const Color(0xFFDCFCE7),
      ),
      _KpiData(
        label: 'ROI',
        value: state.roiAnalytics.isLoading && !state.roiAnalytics.data.hasData
            ? '—'
            : roi != null
                ? '${roi.round()}%'
                : '—',
        icon: LucideIcons.trendingUp,
        iconColor: const Color(0xFF0D9488),
        iconBg: const Color(0xFFCCFBF1),
      ),
      _KpiData(
        label: 'ACTIVE AUTOMATIONS',
        value: state.automations.isLoading && state.automations.data.isEmpty
            ? '—'
            : '${state.activeAutomationsCount}',
        icon: LucideIcons.clock,
        iconColor: const Color(0xFF4F46E5),
        iconBg: const Color(0xFFE0E7FF),
      ),
      _KpiData(
        label: 'CONV. RATE',
        value: convRate != null
            ? '${convRate.toStringAsFixed(1)}%'
            : 'Unavailable',
        icon: LucideIcons.target,
        iconColor: const Color(0xFF9333EA),
        iconBg: const Color(0xFFF3E8FF),
      ),
    ];

    if (screenWidth >= 900) {
      return Row(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            Expanded(child: _buildKpiCard(cards[i])),
            if (i < cards.length - 1) const SizedBox(width: 14),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _buildKpiCard(cards[0])),
            const SizedBox(width: 10),
            Expanded(child: _buildKpiCard(cards[1])),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _buildKpiCard(cards[2])),
            const SizedBox(width: 10),
            Expanded(child: _buildKpiCard(cards[3])),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiCard(_KpiData data) {
    return AppCard(
      topAccentColor: data.iconColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    data.value,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: data.iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(data.icon, color: data.iconColor, size: 17),
          ),
        ],
      ),
    );
  }

  Widget _buildUnderlineTabs(bool isMobile) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (int index = 0; index < _tabs.length; index++) ...[
            if (index > 0) SizedBox(width: isMobile ? 6 : 8),
            _buildSingleUnderlineTab(index, isMobile),
          ],
        ],
      ),
    );
  }

  Widget _buildSingleUnderlineTab(int index, bool isMobile) {
    final isSelected = _activeTab == index;
    final tab = _tabs[index];
    const activeColor = Color(0xFF166534);
    return InkWell(
      onTap: () {
        setState(() => _activeTab = index);
        if (index == 3) {
          ref.read(marketingStateProvider.notifier).loadRoiAnalytics();
        }
      },
      borderRadius: BorderRadius.circular(isMobile ? 8 : 10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 10 : 16,
          vertical: isMobile ? 6 : 10,
        ),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : Colors.white,
          borderRadius: BorderRadius.circular(isMobile ? 8 : 10),
          border: Border.all(
            color: isSelected ? activeColor : const Color(0xFFE2E8F0),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.22),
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
              tab.icon,
              size: isMobile ? 12 : 14,
              color: isSelected ? Colors.white : const Color(0xFF64748B),
            ),
            SizedBox(width: isMobile ? 5 : 7),
            Text(
              tab.label,
              style: TextStyle(
                fontSize: isMobile ? 11 : 12.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTabBody(
    double screenWidth,
    bool isMobile,
    MarketingState state,
  ) {
    switch (_activeTab) {
      case 0:
        return _buildAllCampaignsTab(isMobile, state);
      case 1:
        return _buildMessageTemplatesTab(isMobile, state);
      case 2:
        return _buildTriggerAutomationsTab(isMobile, state);
      case 3:
        return _buildRoiReportsTab(isMobile, state);
      default:
        return const SizedBox.shrink();
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 0: ALL CAMPAIGNS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildAllCampaignsTab(bool isMobile, MarketingState state) {
    final campaignsRes = state.campaigns;
    final allCampaigns = campaignsRes.data;

    final availableStatuses = <String>{
      'All',
      'draft',
      'scheduled',
      'sent',
      'failed',
      ...allCampaigns.map((c) => c.campaignStatus.trim().toLowerCase()),
    }.toList();

    if (!availableStatuses.contains(_campaignFilter)) {
      _campaignFilter = 'All';
    }

    final filtered = allCampaigns.where((c) {
      final matchesStatus = _campaignFilter == 'All' ||
          c.campaignStatus.trim().toLowerCase() == _campaignFilter;
      final matchesQuery = _searchQuery.isEmpty ||
          c.campaignName.toLowerCase().contains(_searchQuery) ||
          (c.messageTitle ?? '').toLowerCase().contains(_searchQuery) ||
          c.targetAudience.toLowerCase().contains(_searchQuery);
      return matchesStatus && matchesQuery;
    }).toList();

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
          if (!isMobile)
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: TextField(
                      controller: _campaignSearchController,
                      onChanged: _onSearchChanged,
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Search campaigns by name...',
                        hintStyle: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF94A3B8),
                        ),
                        prefixIcon: const Icon(
                          LucideIcons.search,
                          size: 16,
                          color: Color(0xFF94A3B8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFFCFDFF),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                const Text(
                  'Filter Status:',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 145,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _campaignFilter,
                    isExpanded: true,
                    onChanged: (val) =>
                        setState(() => _campaignFilter = val ?? 'All'),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:
                            const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:
                            const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    items: availableStatuses.map((st) {
                      return DropdownMenuItem(
                        value: st,
                        child: Text(
                          st == 'All' ? 'All Status' : _capitalize(st),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _campaignSearchController,
                  onChanged: _onSearchChanged,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search campaigns by name...',
                    prefixIcon: const Icon(LucideIcons.search, size: 16),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: _buildFilterPillGroup(
                    options: availableStatuses,
                    selected: _campaignFilter,
                    onSelect: (val) => setState(() => _campaignFilter = val),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          if (campaignsRes.isLoading && allCampaigns.isEmpty)
            _buildLoadingState('Loading campaigns...')
          else if (campaignsRes.hasError && allCampaigns.isEmpty)
            _buildErrorState(
              campaignsRes.error ?? 'Failed to load campaigns.',
              () => ref.read(marketingStateProvider.notifier).loadCampaigns(),
            )
          else if (filtered.isEmpty)
            _buildEmptyState(
              LucideIcons.megaphone,
              'No Campaigns Found',
              allCampaigns.isEmpty
                  ? 'Create a new Email campaign to get started.'
                  : 'No campaigns match your current search or status filter.',
            )
          else
            Column(
              children: filtered
                  .map((cmp) => _buildCampaignCard(cmp, isMobile, state))
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildCampaignCard(
    MarketingCampaignModel cmp,
    bool isMobile,
    MarketingState state,
  ) {
    final isBusy = state.busyIds.contains(cmp.id);
    final normalizedStatus = cmp.campaignStatus.trim().toLowerCase();
    final isSent = normalizedStatus == 'sent';
    final isFailed = normalizedStatus == 'failed';

    final badgeBg = isSent
        ? const Color(0xFFDCFCE7)
        : isFailed
            ? const Color(0xFFFEE2E2)
            : const Color(0xFFF1F5F9);
    final badgeFg = isSent
        ? const Color(0xFF15803D)
        : isFailed
            ? const Color(0xFFDC2626)
            : const Color(0xFF475569);

    final leftPart = Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            LucideIcons.mail,
            color: Color(0xFF2563EB),
            size: 18,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    cmp.campaignName,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _capitalize(cmp.campaignStatus),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                'ID: #${cmp.id} • ${cmp.campaignType} • Target: ${cmp.targetAudience} (${cmp.totalRecipients} users) • Sent: ${cmp.sentCount}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final roiText = cmp.roiPercentage % 1 == 0
        ? '${cmp.roiPercentage.toStringAsFixed(0)}% ROI'
        : '${cmp.roiPercentage.toStringAsFixed(1)}% ROI';

    final rightPart = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              roiText,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF15803D),
              ),
            ),
            Text(
              '${cmp.conversionCount} Conv.',
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        if (cmp.isEligibleForLaunch)
          ElevatedButton(
            onPressed: isBusy ? null : () => _launchCampaign(cmp),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              isBusy ? 'Launching...' : 'Launch',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        OutlinedButton(
          onPressed: () => showDialog(
            context: context,
            builder: (_) => CampaignDetailsDialog(
              campaign: cmp,
              onEdit: () => _openComposeDialog(initialCampaign: cmp),
              onDelete: () => _deleteCampaign(cmp),
            ),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF334155),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            'Details',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
        _squareIconButton(
          icon: LucideIcons.pencil,
          tooltip: 'Edit Campaign',
          onTap: () => _openComposeDialog(initialCampaign: cmp),
        ),
        _squareIconButton(
          icon: LucideIcons.trash2,
          tooltip: 'Delete Campaign',
          color: const Color(0xFFDC2626),
          borderColor: const Color(0xFFFECACA),
          onTap: isBusy ? () {} : () => _deleteCampaign(cmp),
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 18,
        vertical: isMobile ? 12 : 14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leftPart,
                const SizedBox(height: 10),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 10),
                rightPart,
              ],
            )
          : Row(
              children: [
                Expanded(child: leftPart),
                const SizedBox(width: 16),
                rightPart,
              ],
            ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: MESSAGE TEMPLATES
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMessageTemplatesTab(bool isMobile, MarketingState state) {
    final res = state.templates;
    final allTemplates = _mergedTemplates(res.data);

    final totalCount = allTemplates.length;
    final customCount =
        allTemplates.where((t) => t.isVerified != true).length;
    final verifiedCount =
        allTemplates.where((t) => t.isVerified == true).length;

    final filtered = allTemplates.where((t) {
      if (_templateFilter == 'Custom') return t.isVerified != true;
      if (_templateFilter == 'Verified') return t.isVerified == true;
      return true;
    }).toList();

    return Container(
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
                  Text(
                    'Message Templates',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF14532D),
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Choose from verified templates or create and reuse your own custom campaign templates.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _templateFilterChip(
                          label: 'All ($totalCount)',
                          selected: _templateFilter == 'All',
                          onTap: () => setState(() => _templateFilter = 'All'),
                        ),
                        _templateFilterChip(
                          label: '⭐ Custom ($customCount)',
                          selected: _templateFilter == 'Custom',
                          onTap: () =>
                              setState(() => _templateFilter = 'Custom'),
                        ),
                        _templateFilterChip(
                          label: 'Verified ($verifiedCount)',
                          selected: _templateFilter == 'Verified',
                          onTap: () =>
                              setState(() => _templateFilter = 'Verified'),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _openTemplateDialog(),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text(
                      'Create Custom Template',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF166534),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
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
          const SizedBox(height: 18),
          if (filtered.isEmpty)
            _buildEmptyState(
              LucideIcons.fileText,
              'No Templates Found',
              'Click "+ Create Custom Template" to create your first reusable template.',
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 680;
                if (!twoCols) {
                  return Column(
                    children: [
                      for (int i = 0; i < filtered.length; i++) ...[
                        _buildTemplateCard(filtered[i], state),
                        if (i < filtered.length - 1) const SizedBox(height: 14),
                      ],
                    ],
                  );
                }
                final rows = <Widget>[];
                for (int i = 0; i < filtered.length; i += 2) {
                  final first = filtered[i];
                  final second = i + 1 < filtered.length ? filtered[i + 1] : null;
                  rows.add(
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: _buildTemplateCard(first, state)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: second != null
                                ? _buildTemplateCard(second, state)
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  );
                  if (i + 2 < filtered.length) rows.add(const SizedBox(height: 14));
                }
                return Column(children: rows);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTemplateCard(
    MarketingTemplateModel tpl,
    MarketingState state,
  ) {
    final isBusy = state.busyIds.contains(tpl.id);
    return Container(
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _capitalize(tpl.channel),
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  tpl.category ?? 'ID #${tpl.id}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
              const Spacer(),
              if (!tpl.id.startsWith('verified-')) ...[
                _squareIconButton(
                  icon: LucideIcons.pencil,
                  tooltip: 'Edit Template',
                  onTap: () => _openTemplateDialog(existing: tpl),
                ),
                const SizedBox(width: 6),
                _squareIconButton(
                  icon: LucideIcons.trash2,
                  tooltip: 'Delete Template',
                  color: const Color(0xFFDC2626),
                  borderColor: const Color(0xFFFECACA),
                  onTap: isBusy ? () {} : () => _deleteTemplate(tpl),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            tpl.name,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              '"${tpl.body}"',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: Color(0xFF475569),
                height: 1.45,
              ),
            ),
          ),
          const Spacer(),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _openComposeDialog(
                initialCampaignName: tpl.name,
                initialSubject: tpl.subject,
                initialBody: tpl.body,
              ),
              icon: const Icon(LucideIcons.sparkles, size: 14),
              label: const Text(
                'Use This Template',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF166534),
                side: const BorderSide(color: Color(0xFF166534)),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 2: TRIGGER AUTOMATIONS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTriggerAutomationsTab(bool isMobile, MarketingState state) {
    final res = state.automations;
    final automations = res.data;

    return Container(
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
                  Text(
                    'Marketing & Engagement Automations',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF14532D),
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Configure automated messages triggered by customer lifecycle events.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => _openTriggerDialog(),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: const Text(
                  'Configure New Trigger',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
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
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (res.isLoading && automations.isEmpty)
            _buildLoadingState('Loading trigger automations...')
          else if (res.hasError && automations.isEmpty)
            _buildErrorState(
              res.error ?? 'Failed to load automations.',
              () => ref.read(marketingStateProvider.notifier).loadAutomations(),
            )
          else if (automations.isEmpty)
            _buildEmptyState(
              LucideIcons.zap,
              'No Trigger Automations Configured',
              'Click "+ Configure New Trigger" to create a lifecycle automation.',
            )
          else
            Column(
              children: automations
                  .map((aut) => _buildAutomationCard(aut, isMobile, state))
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildAutomationCard(
    MarketingAutomationModel aut,
    bool isMobile,
    MarketingState state,
  ) {
    final isBusy = state.busyIds.contains(aut.id);
    final isActive = aut.isActive;

    final leftInfo = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color:
                isActive ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            LucideIcons.zap,
            color:
                isActive ? const Color(0xFF15803D) : const Color(0xFF64748B),
            size: 18,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    aut.name,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _capitalize(aut.channel),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Trigger: ${aut.triggerEvent}'
                '${aut.templateId != null ? ' • Template #${aut.templateId}' : ''}'
                '${aut.timing != null ? ' • Timing: ${aut.timing}' : ''}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      ],
    );

    final rightControls = Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (aut.sentCount != null || aut.conversionCount != null)
          Column(
            crossAxisAlignment:
                isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              if (aut.sentCount != null)
                Text(
                  'Sent: ${aut.sentCount}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF15803D),
                  ),
                ),
              if (aut.conversionCount != null)
                Text(
                  'Conversions: ${aut.conversionCount}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
            ],
          ),
        InkWell(
          onTap: isBusy ? null : () => _toggleAutomation(aut),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: isActive
                  ? const Color(0xFFDCFCE7)
                  : const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFDC2626),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  isActive ? 'Active' : 'Paused',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isActive
                        ? const Color(0xFF15803D)
                        : const Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
          ),
        ),
        ElevatedButton.icon(
          onPressed: isBusy ? null : () => _runTrigger(aut),
          icon: const Icon(LucideIcons.zap, size: 13),
          label: const Text(
            'Run Trigger',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF166534),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        _squareIconButton(
          icon: LucideIcons.pencil,
          tooltip: 'Edit Trigger',
          onTap: () => _openTriggerDialog(existing: aut),
        ),
        _squareIconButton(
          icon: LucideIcons.trash2,
          tooltip: 'Delete Trigger',
          color: const Color(0xFFDC2626),
          borderColor: const Color(0xFFFECACA),
          onTap: isBusy ? () {} : () => _deleteAutomation(aut),
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leftInfo,
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 10),
                rightControls,
              ],
            )
          : Row(
              children: [
                Expanded(child: leftInfo),
                const SizedBox(width: 16),
                rightControls,
              ],
            ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 3: ADVANCED ROI REPORTS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildRoiReportsTab(bool isMobile, MarketingState state) {
    final res = state.roiAnalytics;
    final roi = res.data;
    final effectiveRoi = roi.effectiveRoiPercent;
    final sentCampaigns = state.campaigns.data
        .where((c) =>
            c.campaignStatus.trim().toLowerCase() == 'sent' || c.sentCount > 0)
        .toList();

    return Container(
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
            crossAxisAlignment: WrapCrossAlignment.start,
            spacing: 12,
            runSpacing: 10,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        LucideIcons.trendingUp,
                        size: 18,
                        color: Color(0xFF166534),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Email Category Campaign ROI Analysis',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF14532D),
                          ),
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
                      const Text(
                        'Mathematical Formula:',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'ROI = ((Total Revenue Generated - Campaign Cost) / Campaign Cost) × 100',
                          style: TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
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
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.check,
                          size: 12,
                          color: Color(0xFF15803D),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Dynamic Sales Attribution Active',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => ref
                        .read(marketingStateProvider.notifier)
                        .loadRoiAnalytics(),
                    icon: const Icon(LucideIcons.refreshCw, size: 13),
                    label:
                        const Text('Refresh ROI', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (res.isLoading && !roi.hasData)
            _buildLoadingState('Loading ROI analytics...')
          else if (res.hasError && !roi.hasData)
            _buildErrorState(
              res.error ?? 'Failed to load ROI analytics.',
              () =>
                  ref.read(marketingStateProvider.notifier).loadRoiAnalytics(),
            )
          else if (!roi.hasData)
            _buildEmptyState(
              LucideIcons.barChart2,
              'No ROI Analytics Available',
              'Aggregate marketing spend and revenue metrics will appear here once recorded.',
            )
          else ...[
            if (roi.hasCategoryBreakdown)
              LayoutBuilder(
                builder: (context, constraints) {
                  final bulk = roi.bulkMarketing ?? const MarketingRoiCategoryModel();
                  final trans = roi.transactional ?? const MarketingRoiCategoryModel();
                  final auto = roi.autoFlows ?? const MarketingRoiCategoryModel();

                  final cards = [
                    _roiCategoryCard(
                      title: 'Bulk Marketing Emails',
                      openRate: bulk.openRate,
                      revenueFormatted: bulk.revenueFormatted,
                      costLabel: 'Campaign Cost: ${bulk.costFormatted}',
                      roiText: 'Estimated ROI: ${bulk.roi}',
                      footerRight: bulk.conversions != null
                          ? 'Delivered: ${bulk.sentCount} • Conv: ${bulk.conversions}'
                          : 'Delivered: ${bulk.sentCount}',
                      bgColor: const Color(0xFFF0FDF4).withValues(alpha: 0.65),
                      borderColor: const Color(0xFFBBF7D0),
                      accentColor: const Color(0xFF166534),
                      badgeColor: const Color(0xFF15803D),
                    ),
                    _roiCategoryCard(
                      title: 'Transactional Emails',
                      openRate: trans.openRate,
                      revenueFormatted: trans.revenueFormatted,
                      costLabel: 'Dispatch Overhead: ${trans.costFormatted}',
                      roiText: 'Estimated ROI: ${trans.roi}',
                      footerRight: 'Sent: ${trans.sentCount}',
                      bgColor: const Color(0xFFEFF6FF).withValues(alpha: 0.75),
                      borderColor: const Color(0xFFBFDBFE),
                      accentColor: const Color(0xFF1D4ED8),
                      badgeColor: const Color(0xFF2563EB),
                    ),
                    _roiCategoryCard(
                      title: 'Trigger & Auto-Flows',
                      openRate: auto.openRate,
                      revenueFormatted: auto.revenueFormatted,
                      costLabel: 'Trigger Overhead: ${auto.costFormatted}',
                      roiText: 'Estimated ROI: ${auto.roi}',
                      footerRight: auto.conversions != null
                          ? 'Trigger Sent: ${auto.sentCount} • Conv: ${auto.conversions}'
                          : 'Trigger Sent: ${auto.sentCount}',
                      bgColor: const Color(0xFFFFF7ED).withValues(alpha: 0.8),
                      borderColor: const Color(0xFFFED7AA),
                      accentColor: const Color(0xFFC2410C),
                      badgeColor: const Color(0xFFEA580C),
                    ),
                  ];

                  if (constraints.maxWidth >= 860) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < cards.length; i++) ...[
                            Expanded(child: cards[i]),
                            if (i < cards.length - 1) const SizedBox(width: 14),
                          ],
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (int i = 0; i < cards.length; i++) ...[
                        cards[i],
                        if (i < cards.length - 1) const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final cards = [
                    _roiMetricCard(
                      title: 'Total Marketing Spend',
                      value: '₹${roi.totalSpent.toStringAsFixed(0)}',
                      bgColor: const Color(0xFFEFF6FF).withValues(alpha: 0.75),
                      borderColor: const Color(0xFFBFDBFE),
                      accentColor: const Color(0xFF2563EB),
                    ),
                    _roiMetricCard(
                      title: 'Revenue Generated',
                      value: '₹${roi.revenueGenerated.toStringAsFixed(0)}',
                      bgColor: const Color(0xFFF0FDF4).withValues(alpha: 0.65),
                      borderColor: const Color(0xFFBBF7D0),
                      accentColor: const Color(0xFF166534),
                    ),
                    _roiMetricCard(
                      title: 'ROI Percentage',
                      value: effectiveRoi != null
                          ? '${effectiveRoi.toStringAsFixed(effectiveRoi % 1 == 0 ? 0 : 1)}%'
                          : '0%',
                      bgColor: const Color(0xFFFFF7ED).withValues(alpha: 0.8),
                      borderColor: const Color(0xFFFED7AA),
                      accentColor: const Color(0xFFEA580C),
                    ),
                  ];

                  if (constraints.maxWidth >= 740) {
                    return Row(
                      children: [
                        for (int i = 0; i < cards.length; i++) ...[
                          Expanded(child: cards[i]),
                          if (i < cards.length - 1) const SizedBox(width: 14),
                        ],
                      ],
                    );
                  }
                  return Column(
                    children: [
                      for (int i = 0; i < cards.length; i++) ...[
                        cards[i],
                        if (i < cards.length - 1) const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              ),
            const SizedBox(height: 20),
            const Text(
              'Campaign Performance Comparison',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            if (roi.campaignBreakdown.isNotEmpty)
              ...roi.campaignBreakdown.map((item) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          (item['name'] ?? 'Campaign').toString(),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        'ROI: ${item['roi_percent'] ?? 0}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ],
                  ),
                );
              })
            else if (sentCampaigns.isNotEmpty)
              ...sentCampaigns.map((cmp) {
                final progress = (cmp.roiPercentage / 250).clamp(0.05, 1.0);
                final roiStr = cmp.roiPercentage % 1 == 0
                    ? cmp.roiPercentage.toStringAsFixed(0)
                    : cmp.roiPercentage.toStringAsFixed(1);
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              cmp.campaignName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'ROI: +$roiStr%',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF15803D),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: const Color(0xFFE2E8F0),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF166534),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text(
                            'Sent: ${cmp.sentCount} • Delivered: ${cmp.deliveredCount} • Cost: ₹${cmp.campaignCost.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          Text(
                            'Attributed Rev: ₹${cmp.attributedRevenue.toStringAsFixed(0)} • Conversions: ${cmp.conversionCount} (${cmp.leadConversionRate}%)',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              })
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'No sent campaigns yet. Dispatch a campaign to view live ROI comparison.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _roiCategoryCard({
    required String title,
    required String openRate,
    required String revenueFormatted,
    required String costLabel,
    required String roiText,
    required String footerRight,
    required Color bgColor,
    required Color borderColor,
    required Color accentColor,
    required Color badgeColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$openRate Open',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Total Revenue Generated',
            style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              revenueFormatted,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F172A),
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            costLabel,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  roiText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                footerRight,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _roiMetricCard({
    required String title,
    required String value,
    required Color bgColor,
    required Color borderColor,
    required Color accentColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── SHARED STATE & UI HELPERS ──
  Widget _buildLoadingState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Center(
        child: Column(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Color(0xFF166534),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String message, VoidCallback onRetry) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        children: [
          const Icon(
            LucideIcons.triangleAlert,
            color: Color(0xFFDC2626),
            size: 28,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF991B1B),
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
    );
  }

  Widget _buildEmptyState(IconData icon, String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(
          children: [
            Icon(
              icon,
              size: 40,
              color: const Color(0xFF94A3B8).withValues(alpha: 0.6),
            ),
            const SizedBox(height: 12),
            Text(
              title,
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
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _templateFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected
                ? const Color(0xFF0F172A)
                : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterPillGroup({
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelect,
  }) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((opt) {
          final isSelected = opt == selected;
          return InkWell(
            onTap: () => onSelect(opt),
            borderRadius: BorderRadius.circular(7),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                opt == 'All' ? 'All' : _capitalize(opt),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected
                      ? const Color(0xFF0F172A)
                      : const Color(0xFF64748B),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _squareIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color color = const Color(0xFF475569),
    Color borderColor = const Color(0xFFE2E8F0),
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Icon(icon, size: 15, color: color),
        ),
      ),
    );
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}

class _KpiData {
  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;

  const _KpiData({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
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
    return SizedBox.expand(
      child: Align(
        alignment: Alignment.centerLeft,
        child: child,
      ),
    );
  }

  @override
  bool shouldRebuild(_StickyTabNavDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../widgets/app_ui_kit.dart';
import '../widgets/compose_email_campaign_dialog.dart';
import '../widgets/marketing_dialogs.dart';

class _MarketingTab {
  final String label;
  final IconData icon;
  const _MarketingTab(this.label, this.icon);
}

class MarketingPage extends StatefulWidget {
  const MarketingPage({super.key});

  @override
  State<MarketingPage> createState() => _MarketingPageState();
}

class _MarketingPageState extends State<MarketingPage> {
  int _activeTab = 2; // Default to Trigger Automations
  String _templateFilter = 'All'; // All | Custom | Verified
  String _campaignFilter = 'All'; // All | Sent | Draft | Scheduled
  final TextEditingController _campaignSearchController =
      TextEditingController();

  static const List<_MarketingTab> _tabs = [
    _MarketingTab('All Campaigns', LucideIcons.flag),
    _MarketingTab('Message Templates', LucideIcons.messageSquare),
    _MarketingTab('Trigger Automations', LucideIcons.settings),
    _MarketingTab('Advanced ROI Reports', LucideIcons.barChart2),
  ];

  final List<Map<String, dynamic>> _campaigns = [
    {
      'id': 'cmp_58',
      'campaignNumber': 58,
      'name': 'Festive Loyalty Kickoff',
      'status': 'Sent',
      'budget': 450.0,
      'recurring': false,
      'audienceGroup': 'VIP Customers',
      'recipients': 11,
      'coupon': 'FEST20',
      'subject': 'Exclusive 20% Festive Savings Inside!',
      'body':
          'Hi {name}, thank you for being a valued VIP! Enjoy 20% OFF using code FEST20.',
      'revenue': 1282.0,
      'conversions': 1,
      'createdAt': '2 days ago',
    },
    {
      'id': 'cmp_57',
      'campaignNumber': 57,
      'name': 'New Arrivals Newsletter',
      'status': 'Sent',
      'budget': 600.0,
      'recurring': true,
      'audienceGroup': 'Active Retail Buyers',
      'recipients': 12,
      'coupon': 'NEW15',
      'subject': 'Fresh Stock Just Landed — Early Access',
      'body':
          'Hi {name}, explore our newest collection with priority member pricing.',
      'revenue': 1710.0,
      'conversions': 2,
      'createdAt': '5 days ago',
    },
    {
      'id': 'cmp_34',
      'campaignNumber': 34,
      'name': 'Abandoned Cart Recovery Campaign',
      'status': 'Sent',
      'budget': 250.0,
      'recurring': false,
      'audienceGroup': 'All Registered Customers',
      'recipients': 10,
      'coupon': 'CART5',
      'subject': 'You left items in your cart!',
      'body':
          'Hey {name}, complete your order today and save 5% with code CART5.',
      'revenue': 700.0,
      'conversions': 1,
      'createdAt': '1 week ago',
    },
  ];

  final List<Map<String, dynamic>> _templates = [
    {
      'id': 'tpl_1',
      'title': 'Festival Discount Newsletter',
      'channel': 'Email',
      'category': 'Festival Offer',
      'subject': 'Celebrate Diwali/New Year with 20% OFF!',
      'body':
          'Hi {name}, celebrate Diwali/New Year with 20% OFF using code FEST20. Valid till Monday!',
      'verified': true,
    },
    {
      'id': 'tpl_2',
      'title': 'Abandoned Cart Recovery',
      'channel': 'Email',
      'category': 'Automation',
      'subject': 'You left something behind in your cart!',
      'body':
          'Hey {name}, you left something behind! Complete your order now and get 5% additional discount. Code: CART5',
      'verified': true,
    },
    {
      'id': 'tpl_3',
      'title': 'Product Launch Newsletter',
      'channel': 'Email',
      'category': 'Promotional',
      'subject': 'Introducing Our New Laptop Line Up',
      'body':
          'Dear {name}, we are thrilled to introduce our new laptop line up. Enjoy exclusive wholesale pre-booking pricing inside.',
      'verified': true,
    },
    {
      'id': 'tpl_4',
      'title': 'Birthday Gift Email',
      'channel': 'Email',
      'category': 'Birthday',
      'subject': 'Happy Birthday! Here is 15% OFF Your Order',
      'body':
          'Happy Birthday {name}! Grab 15% OFF on your special day using code BDAY15.',
      'verified': true,
    },
    {
      'id': 'tpl_5',
      'title': 'Quick Feedback Survey',
      'channel': 'Email',
      'category': 'Engagement',
      'subject': 'How was your shopping experience?',
      'body':
          'Hi {name}, how was your shopping experience? Rate us to earn 50 reward points instantly!',
      'verified': true,
    },
  ];

  final List<Map<String, dynamic>> _automations = [
    {
      'id': 'trg_1',
      'title': 'Birthday Wish',
      'triggerKey': 'customer_birthday',
      'channel': 'Email',
      'timing': 'Instant (09:00 AM)',
      'subject': 'Happy Birthday from Cliks Business!',
      'body':
          'Happy Birthday {name}! Enjoy a special gift from {company} with code {coupon}.',
      'sent': 45,
      'conv': 12,
      'active': true,
    },
    {
      'id': 'trg_2',
      'title': 'Anniversary Wish',
      'triggerKey': 'customer_anniversary',
      'channel': 'Email',
      'timing': 'Instant (10:00 AM)',
      'subject': 'Celebrating Another Year With You!',
      'body':
          'Happy Anniversary {name}! Thank you for trusting {company}. Use {coupon} on your next order.',
      'sent': 12,
      'conv': 3,
      'active': true,
    },
    {
      'id': 'trg_3',
      'title': 'Payment Follow-up',
      'triggerKey': 'invoice_due',
      'channel': 'Email',
      'timing': '2 Days after due date',
      'subject': 'Friendly Reminder: Invoice Due',
      'body':
          'Hi {name}, this is a quick reminder from {company} regarding your pending invoice.',
      'sent': 340,
      'conv': 298,
      'active': true,
    },
    {
      'id': 'trg_4',
      'title': 'Abandoned Cart & Win-Back',
      'triggerKey': 'cart_abandoned',
      'channel': 'Email',
      'timing': '4 Hours after abandonment',
      'subject': 'Complete Your Order & Save Extra!',
      'body':
          'Hey {name}, your items are waiting! Complete checkout with {coupon}.',
      'sent': 0,
      'conv': 0,
      'active': false,
    },
  ];

  @override
  void dispose() {
    _campaignSearchController.dispose();
    super.dispose();
  }

  // ── DYNAMIC KPI COMPUTATIONS ──
  int get _totalReach {
    final sentCampaigns = _campaigns
        .where((c) => c['status'] == 'Sent')
        .fold<int>(0, (sum, c) => sum + ((c['recipients'] as num?)?.toInt() ?? 0));
    return sentCampaigns;
  }

  String get _avgRoiLabel {
    final sentCampaigns =
        _campaigns.where((c) => c['status'] == 'Sent').toList();
    if (sentCampaigns.isEmpty) return '0%';
    double totalSpend = 0;
    double totalRev = 0;
    for (final c in sentCampaigns) {
      totalSpend += (c['budget'] as num?)?.toDouble() ?? 0;
      totalRev += (c['revenue'] as num?)?.toDouble() ?? 0;
    }
    if (totalSpend <= 0) return '0%';
    final roi = ((totalRev - totalSpend) / totalSpend) * 100;
    return '${roi.round()}%';
  }

  int get _activeAutomationsCount =>
      _automations.where((a) => a['active'] == true).length;

  String get _convRateLabel {
    final sent = _totalReach;
    if (sent == 0) return '0.0%';
    final conv = _campaigns
        .where((c) => c['status'] == 'Sent')
        .fold<int>(0, (s, c) => s + ((c['conversions'] as num?)?.toInt() ?? 0));
    final rate = (conv / sent) * 100;
    return '${rate.toStringAsFixed(1)}%';
  }

  // ── DIALOG ACTIONS ──
  Future<void> _openComposeDialog({
    Map<String, dynamic>? initialCampaign,
    String? initialSubject,
    String? initialBody,
    String? initialCampaignName,
  }) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => ComposeEmailCampaignDialog(
        templates: _templates,
        initialCampaign: initialCampaign,
        initialSubject: initialSubject,
        initialBody: initialBody,
        initialCampaignName: initialCampaignName,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      final idx = _campaigns.indexWhere((c) => c['id'] == result['id']);
      if (idx >= 0) {
        _campaigns[idx] = result;
      } else {
        _campaigns.insert(0, result);
      }
      if (initialCampaign == null) {
        _activeTab = 0;
      }
    });
    AppSnackbar.show(
      context,
      initialCampaign != null
          ? 'Campaign "${result['name']}" updated.'
          : result['status'] == 'Sent'
              ? 'Campaign "${result['name']}" launched to ${result['recipients']} recipients!'
              : 'Campaign "${result['name']}" saved as ${result['status']}.',
      type: SnackType.success,
    );
  }

  Future<void> _openTriggerDialog({Map<String, dynamic>? existing}) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => TriggerAutomationDialog(initialTrigger: existing),
    );
    if (result == null || !mounted) return;
    setState(() {
      final idx = _automations.indexWhere((a) => a['id'] == result['id']);
      if (idx >= 0) {
        _automations[idx] = result;
      } else {
        _automations.add(result);
      }
    });
    AppSnackbar.show(
      context,
      existing != null
          ? 'Trigger "${result['title']}" updated.'
          : 'Trigger "${result['title']}" created & saved.',
      type: SnackType.success,
    );
  }

  Future<void> _runTrigger(Map<String, dynamic> automation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Please Confirm',
        message:
            'Execute trigger "${automation['title']}" now for eligible customers?',
        confirmLabel: 'Confirm',
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      automation['sent'] = ((automation['sent'] as int?) ?? 0) + 5;
      automation['conv'] = ((automation['conv'] as int?) ?? 0) + 1;
    });
    AppSnackbar.show(
      context,
      'Executed "${automation['title']}" for 5 eligible customers.',
      type: SnackType.success,
    );
  }

  Future<void> _deleteTrigger(Map<String, dynamic> automation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Delete Trigger?',
        message:
            'Remove automation "${automation['title']}"? This action cannot be undone.',
        confirmLabel: 'Delete',
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _automations.removeWhere((a) => a['id'] == automation['id']);
    });
    AppSnackbar.show(
      context,
      'Deleted trigger "${automation['title']}".',
      type: SnackType.info,
    );
  }

  Future<void> _openCustomTemplateDialog({
    Map<String, dynamic>? existing,
  }) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => CustomTemplateDialog(initialTemplate: existing),
    );
    if (result == null || !mounted) return;
    setState(() {
      final idx = _templates.indexWhere((t) => t['id'] == result['id']);
      if (idx >= 0) {
        _templates[idx] = result;
      } else {
        _templates.insert(0, result);
      }
    });
    AppSnackbar.show(
      context,
      existing != null
          ? 'Template "${result['title']}" updated.'
          : 'Custom template "${result['title']}" created.',
      type: SnackType.success,
    );
  }

  Future<void> _deleteTemplate(Map<String, dynamic> tpl) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Delete Template?',
        message: 'Delete custom template "${tpl['title']}"?',
        confirmLabel: 'Delete',
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _templates.removeWhere((t) => t['id'] == tpl['id']);
    });
    AppSnackbar.show(
      context,
      'Deleted template "${tpl['title']}".',
      type: SnackType.info,
    );
  }

  Future<void> _deleteCampaign(Map<String, dynamic> cmp) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => MarketingConfirmDialog(
        title: 'Delete Campaign?',
        message: 'Delete campaign "${cmp['name']}" permanently?',
        confirmLabel: 'Delete',
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _campaigns.removeWhere((c) => c['id'] == cmp['id']);
    });
    AppSnackbar.show(
      context,
      'Deleted campaign "${cmp['name']}".',
      type: SnackType.info,
    );
  }

  void _launchDraftCampaign(Map<String, dynamic> cmp) {
    setState(() {
      cmp['status'] = 'Sent';
      final budget = (cmp['budget'] as num?)?.toDouble() ?? 100.0;
      final rec = (cmp['recipients'] as num?)?.toInt() ?? 12;
      if (((cmp['revenue'] as num?)?.toDouble() ?? 0) == 0) {
        cmp['revenue'] = (budget * 2.8).roundToDouble();
        cmp['conversions'] = (rec * 0.15).ceil();
      }
    });
    AppSnackbar.show(
      context,
      'Campaign "${cmp['name']}" dispatched to ${cmp['recipients']} recipients!',
      type: SnackType.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 950;
    final horizontalPad = isMobile ? 14.0 : 24.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      floatingActionButton: isMobile
          ? Padding(
              padding: const EdgeInsets.only(bottom: 76),
              child: FloatingActionButton.extended(
                onPressed: () => _openComposeDialog(),
                backgroundColor: const Color(0xFF166534),
                elevation: 4,
                icon: const Icon(LucideIcons.plus, color: Colors.white, size: 18),
                label: const Text(
                  'Create Email Campaign',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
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
              isMobile ? 14 : 20,
              horizontalPad,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPageHeader(isMobile),
                  const SizedBox(height: 18),
                  _buildKpiRow(screenWidth),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyTabNavDelegate(
              height: 48,
              child: Container(
                color: const Color(0xFFF8FAFC),
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: _buildUnderlineTabs(),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              16,
              horizontalPad,
              isMobile ? 140 : 40,
            ),
            sliver: SliverToBoxAdapter(
              child: _buildActiveTabBody(screenWidth, isMobile),
            ),
          ),
        ],
      ),
    );
  }

  // ── TOP PAGE HEADER ──
  Widget _buildPageHeader(bool isMobile) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Email Campaigns & Engagement',
                style: TextStyle(
                  fontSize: isMobile ? 19 : 23,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF14532D),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'Draft and automate high-conversion Email newsletters, promotional codes, and automated follow-ups.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        if (!isMobile) ...[
          const SizedBox(width: 16),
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

  // ── 4 KPI CARDS ──
  Widget _buildKpiRow(double screenWidth) {
    final cards = [
      _KpiData(
        label: 'TOTAL REACH',
        value: '$_totalReach',
        icon: LucideIcons.users,
        iconColor: const Color(0xFF16A34A),
        iconBg: const Color(0xFFDCFCE7),
      ),
      _KpiData(
        label: 'AVG. ROI',
        value: _avgRoiLabel,
        icon: LucideIcons.trendingUp,
        iconColor: const Color(0xFF0D9488),
        iconBg: const Color(0xFFCCFBF1),
      ),
      _KpiData(
        label: 'ACTIVE AUTOMATIONS',
        value: '$_activeAutomationsCount',
        icon: LucideIcons.clock,
        iconColor: const Color(0xFF4F46E5),
        iconBg: const Color(0xFFE0E7FF),
      ),
      _KpiData(
        label: 'CONV. RATE',
        value: _convRateLabel,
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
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
                    fontWeight: FontWeight.w700,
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
                      fontSize: 22,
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
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: data.iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(data.icon, color: data.iconColor, size: 18),
          ),
        ],
      ),
    );
  }

  // ── 4 UNDERLINE TABS ──
  Widget _buildUnderlineTabs() {
    return Container(
      height: 48,
      alignment: Alignment.centerLeft,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            for (int index = 0; index < _tabs.length; index++) ...[
              if (index > 0) const SizedBox(width: 10),
              _buildSingleUnderlineTab(index),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSingleUnderlineTab(int index) {
    final isSelected = _activeTab == index;
    final tab = _tabs[index];
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected
                  ? const Color(0xFF166534)
                  : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              tab.icon,
              size: 15,
              color: isSelected
                  ? const Color(0xFF14532D)
                  : const Color(0xFF64748B),
            ),
            const SizedBox(width: 7),
            Text(
              tab.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected
                    ? const Color(0xFF14532D)
                    : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── TAB ROUTER ──
  Widget _buildActiveTabBody(double screenWidth, bool isMobile) {
    switch (_activeTab) {
      case 0:
        return _buildAllCampaignsTab(screenWidth, isMobile);
      case 1:
        return _buildMessageTemplatesTab(screenWidth, isMobile);
      case 2:
        return _buildTriggerAutomationsTab(isMobile);
      case 3:
        return _buildRoiReportsTab(screenWidth, isMobile);
      default:
        return const SizedBox.shrink();
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 0: ALL CAMPAIGNS
  // ═══════════════════════════════════════════════════════════════
  void _openCampaignDetails(Map<String, dynamic> cmp) {
    showDialog(
      context: context,
      builder: (_) => CampaignDetailsDialog(
        campaign: cmp,
        onEdit: () => _openComposeDialog(initialCampaign: cmp),
        onDelete: () => _deleteCampaign(cmp),
      ),
    );
  }

  Widget _buildAllCampaignsTab(double screenWidth, bool isMobile) {
    final query = _campaignSearchController.text.trim().toLowerCase();
    final filtered = _campaigns.where((c) {
      final matchesStatus =
          _campaignFilter == 'All' || c['status'] == _campaignFilter;
      final matchesQuery = query.isEmpty ||
          c['name'].toString().toLowerCase().contains(query) ||
          c['subject'].toString().toLowerCase().contains(query) ||
          (c['coupon'] ?? '').toString().toLowerCase().contains(query) ||
          c['audienceGroup'].toString().toLowerCase().contains(query);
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
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        hintText:
                            'Search campaigns by name, coupon code or target audience...',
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
                          vertical: 0,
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
                  width: 135,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _campaignFilter,
                    isExpanded: true,
                    onChanged: (val) =>
                        setState(() => _campaignFilter = val ?? 'All'),
                    icon: const Icon(
                      LucideIcons.chevronDown,
                      size: 15,
                      color: Color(0xFF64748B),
                    ),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 0,
                      ),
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
                    items: const [
                      DropdownMenuItem(
                        value: 'All',
                        child: Text('All Status', style: TextStyle(fontSize: 12.5)),
                      ),
                      DropdownMenuItem(
                        value: 'Sent',
                        child: Text('Sent', style: TextStyle(fontSize: 12.5)),
                      ),
                      DropdownMenuItem(
                        value: 'Draft',
                        child: Text('Draft', style: TextStyle(fontSize: 12.5)),
                      ),
                      DropdownMenuItem(
                        value: 'Scheduled',
                        child: Text('Scheduled', style: TextStyle(fontSize: 12.5)),
                      ),
                    ],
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
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search campaigns...',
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
                      vertical: 10,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFFCFDFF),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _buildFilterPillGroup(
                  options: const ['All', 'Sent', 'Draft', 'Scheduled'],
                  selected: _campaignFilter,
                  onSelect: (val) => setState(() => _campaignFilter = val),
                ),
              ],
            ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Column(
                  children: [
                    Icon(
                      LucideIcons.megaphone,
                      size: 42,
                      color: const Color(0xFF94A3B8).withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'No matching campaigns found',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Create a new email campaign or adjust your filter.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            )
          else
            Column(
              children: filtered.map((cmp) {
                return _buildCampaignCard(cmp, isMobile);
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildCampaignCard(Map<String, dynamic> cmp, bool isMobile) {
    final status = cmp['status'].toString();
    final isSent = status == 'Sent';
    final isDraft = status == 'Draft';
    final budget = (cmp['budget'] as num?)?.toDouble() ?? 0;
    final revenue = (cmp['revenue'] as num?)?.toDouble() ?? 0;
    final roi = budget > 0 ? (((revenue - budget) / budget) * 100).round() : 0;
    final numId = cmp['campaignNumber'] ?? cmp['id'].toString().hashCode.abs() % 99;
    final recipients = cmp['recipients'] ?? 0;
    final conv = cmp['conversions'] ?? 0;

    final badgeBg = isSent
        ? const Color(0xFFDCFCE7)
        : isDraft
            ? const Color(0xFFF1F5F9)
            : const Color(0xFFDBEAFE);
    final badgeFg = isSent
        ? const Color(0xFF15803D)
        : isDraft
            ? const Color(0xFF475569)
            : const Color(0xFF1D4ED8);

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
                    cmp['name'].toString(),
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
                      status,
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
                'ID: #$numId • Target: ${cmp['audienceGroup']} ($recipients users)',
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

    final rightPart = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment:
              isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Text(
              isSent ? '$roi% ROI' : status,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: isSent
                    ? const Color(0xFF15803D)
                    : const Color(0xFF64748B),
              ),
            ),
            Text(
              '$conv Conv.',
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        if (!isSent)
          ElevatedButton(
            onPressed: () => _launchDraftCampaign(cmp),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Send',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        OutlinedButton(
          onPressed: () => _openCampaignDetails(cmp),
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
          icon: LucideIcons.trash2,
          tooltip: 'Delete Campaign',
          color: const Color(0xFFDC2626),
          borderColor: const Color(0xFFFECACA),
          onTap: () => _deleteCampaign(cmp),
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

  Widget _miniMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: MESSAGE TEMPLATES
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMessageTemplatesTab(double screenWidth, bool isMobile) {
    final totalCount = _templates.length;
    final customCount =
        _templates.where((t) => t['verified'] != true).length;
    final verifiedCount =
        _templates.where((t) => t['verified'] == true).length;

    final filtered = _templates.where((t) {
      if (_templateFilter == 'Custom') return t['verified'] != true;
      if (_templateFilter == 'Verified') return t['verified'] == true;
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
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
                          label: 'Custom ($customCount)',
                          icon: LucideIcons.star,
                          iconColor: const Color(0xFFEAB308),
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
                    onPressed: () => _openCustomTemplateDialog(),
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
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Column(
                  children: [
                    Icon(
                      LucideIcons.fileText,
                      size: 40,
                      color: const Color(0xFF94A3B8).withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'No templates in this filter',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Click "+ Create Custom Template" to add your own reusable template.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 680;
                if (!twoCols) {
                  return Column(
                    children: [
                      for (int i = 0; i < filtered.length; i++) ...[
                        _buildTemplateCard(filtered[i]),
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
                          Expanded(child: _buildTemplateCard(first)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: second != null
                                ? _buildTemplateCard(second)
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  );
                  if (i + 2 < filtered.length) {
                    rows.add(const SizedBox(height: 14));
                  }
                }
                return Column(children: rows);
              },
            ),
        ],
      ),
    );
  }

  Widget _templateFilterChip({
    required String label,
    IconData? icon,
    Color? iconColor,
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
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: iconColor),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected
                    ? const Color(0xFF0F172A)
                    : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTemplateCard(Map<String, dynamic> tpl) {
    final isVerified = tpl['verified'] == true;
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
                  tpl['channel'].toString(),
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
                  tpl['category'].toString(),
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
              const Spacer(),
              if (!isVerified) ...[
                _squareIconButton(
                  icon: LucideIcons.pencil,
                  tooltip: 'Edit Template',
                  onTap: () => _openCustomTemplateDialog(existing: tpl),
                ),
                const SizedBox(width: 6),
                _squareIconButton(
                  icon: LucideIcons.trash2,
                  tooltip: 'Delete Template',
                  color: const Color(0xFFDC2626),
                  borderColor: const Color(0xFFFECACA),
                  onTap: () => _deleteTemplate(tpl),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            tpl['title'].toString(),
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
              '"${tpl['body']}"',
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
                initialCampaignName: tpl['title'].toString(),
                initialSubject: tpl['subject'].toString(),
                initialBody: tpl['body'].toString(),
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
  Widget _buildTriggerAutomationsTab(bool isMobile) {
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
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
                    'Configure automated messages triggered by customer lifecycle events with live status and one-click dispatch.',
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
          if (_automations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  'No trigger automations configured yet.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            Column(
              children: _automations
                  .map((aut) => _buildAutomationCard(aut, isMobile))
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildAutomationCard(Map<String, dynamic> aut, bool isMobile) {
    final isActive = aut['active'] == true;
    final sent = aut['sent'] ?? 0;
    final conv = aut['conv'] ?? 0;

    final leftInfo = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: isActive
                ? const Color(0xFFDCFCE7)
                : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            LucideIcons.zap,
            color: isActive
                ? const Color(0xFF15803D)
                : const Color(0xFF64748B),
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
                    aut['title'].toString(),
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
                      aut['channel'].toString(),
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
              RichText(
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                  children: [
                    const TextSpan(text: 'Trigger: '),
                    TextSpan(
                      text: aut['triggerKey'].toString(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF334155),
                      ),
                    ),
                    const TextSpan(text: '  •  Timing: '),
                    TextSpan(
                      text: aut['timing'].toString(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF334155),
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

    final rightControls = Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment:
              isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Text(
              'Sent: $sent',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF15803D),
              ),
            ),
            Text(
              'Conversions: $conv',
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        InkWell(
          onTap: () {
            setState(() => aut['active'] = !isActive);
            AppSnackbar.show(
              context,
              '"${aut['title']}" is now ${!isActive ? 'Active' : 'Paused'}.',
              type: SnackType.info,
            );
          },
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
          onPressed: () => _runTrigger(aut),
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
          onTap: () => _deleteTrigger(aut),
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
  Widget _buildRoiReportsTab(double screenWidth, bool isMobile) {
    final sentCampaigns =
        _campaigns.where((c) => c['status'] == 'Sent').toList();
    final totalSpend = sentCampaigns.fold<double>(
      0,
      (s, c) => s + ((c['budget'] as num?)?.toDouble() ?? 0),
    );
    final totalRevenue = sentCampaigns.fold<double>(
      0,
      (s, c) => s + ((c['revenue'] as num?)?.toDouble() ?? 0),
    );
    final bulkDelivered = sentCampaigns.fold<int>(
      0,
      (s, c) => s + ((c['recipients'] as num?)?.toInt() ?? 0),
    );
    final bulkRoi = totalSpend > 0
        ? (((totalRevenue - totalSpend) / totalSpend) * 100).round()
        : 0;
    final bulkOpenPct = sentCampaigns.isEmpty ? 0 : 64;

    final totalTrigSent = _automations.fold<int>(
      0,
      (s, a) => s + ((a['sent'] as num?)?.toInt() ?? 0),
    );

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
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.trendingUp,
                        size: 18,
                        color: Color(0xFF166534),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Email Category Campaign ROI Analysis',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF14532D),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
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
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.check,
                      size: 13,
                      color: Color(0xFF15803D),
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Dynamic Sales Attribution Active',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final cards = [
                _roiCategoryCard(
                  title: 'Bulk Marketing Emails',
                  openRate: '$bulkOpenPct% Open',
                  revenue: '₹${totalRevenue.toStringAsFixed(0)}',
                  costLine: 'Campaign Cost: ₹${totalSpend.toStringAsFixed(0)}',
                  estimatedRoi: 'Estimated ROI: $bulkRoi%',
                  rightCount: 'Delivered: $bulkDelivered',
                  bgColor: const Color(0xFFF0FDF4).withValues(alpha: 0.65),
                  borderColor: const Color(0xFFBBF7D0),
                  accentColor: const Color(0xFF166534),
                ),
                _roiCategoryCard(
                  title: 'Transactional Emails',
                  openRate: '85% Open',
                  revenue: '₹8,824',
                  costLine: 'Dispatch Overhead: ₹15',
                  estimatedRoi: 'Estimated ROI: 58727%',
                  rightCount: 'Invoices: 9',
                  bgColor: const Color(0xFFEFF6FF).withValues(alpha: 0.75),
                  borderColor: const Color(0xFFBFDBFE),
                  accentColor: const Color(0xFF2563EB),
                ),
                _roiCategoryCard(
                  title: 'Trigger & Auto-Flows',
                  openRate: '0% Open',
                  revenue: '₹0',
                  costLine: 'Trigger Overhead: ₹0',
                  estimatedRoi: 'Estimated ROI: 0%',
                  rightCount: 'Trigger Sent: $totalTrigSent',
                  bgColor: const Color(0xFFFFF7ED).withValues(alpha: 0.8),
                  borderColor: const Color(0xFFFED7AA),
                  accentColor: const Color(0xFFEA580C),
                ),
              ];

              if (constraints.maxWidth >= 780) {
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
          const SizedBox(height: 22),
          const Text(
            'Campaign Performance Comparison',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          if (sentCampaigns.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Center(
                child: Text(
                  'No sent campaigns yet. Dispatch a campaign to view live ROI comparison.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            ...sentCampaigns.map((c) {
              final budget = (c['budget'] as num?)?.toDouble() ?? 0;
              final rev = (c['revenue'] as num?)?.toDouble() ?? 0;
              final roi =
                  budget > 0 ? (((rev - budget) / budget) * 100).round() : 0;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c['name'].toString(),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          '${c['audienceGroup']} • ${c['recipients']} recipients',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 16,
                      children: [
                        _miniMetric('Cost', '₹${budget.toStringAsFixed(0)}'),
                        _miniMetric('Revenue', '₹${rev.toStringAsFixed(0)}'),
                        _miniMetric('ROI', '$roi%'),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _roiCategoryCard({
    required String title,
    required String openRate,
    required String revenue,
    required String costLine,
    required String estimatedRoi,
    required String rightCount,
    required Color bgColor,
    required Color borderColor,
    required Color accentColor,
  }) {
    return Container(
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  openRate,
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
            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 2),
          Text(
            revenue,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            costLine,
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: borderColor),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  estimatedRoi,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
                Text(
                  rightCount,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── SHARED SMALL HELPERS ──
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
                opt,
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
    return child;
  }

  @override
  bool shouldRebuild(_StickyTabNavDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../widgets/bento/bento.dart';
import '../../../core/network/token_service.dart';
import '../../../data/repositories/subscription_repository.dart';
import '../widgets/plan_features_comparison_table.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionTierData {
  final int tierNumber;
  final String topTag;
  final String name;
  final String headline;
  final String originalMonthlyPrice;
  final String offerMonthlyPrice;
  final String fullAnnualPrice;
  final String discountTag;
  final IconData icon;
  final List<String> features;
  final bool isCurrentPlan;
  final bool isTopTier;
  final Widget? extraWidget;
  final String? billingCycleText;
  final String? billingSubtext;

  const _SubscriptionTierData({
    required this.tierNumber,
    required this.topTag,
    required this.name,
    required this.headline,
    required this.originalMonthlyPrice,
    required this.offerMonthlyPrice,
    required this.fullAnnualPrice,
    required this.discountTag,
    required this.icon,
    required this.features,
    this.isCurrentPlan = false,
    this.isTopTier = false,
    this.extraWidget,
    this.billingCycleText,
    this.billingSubtext,
  });
}

class _SubscriptionPageState extends State<SubscriptionPage>
    with SingleTickerProviderStateMixin {
  // Dark Forest Green brand color palette matching other macOS sections (#135029)
  static const Color _darkForestGreen = Color(0xFF135029);
  static const Color _lightMintGreen = Color(0xFFEAFAE3);
  static const Color _mintBorder = Color(0xFFD1F2C2);

  // Section Navigation Tabs (BUSINESS, FIN-PRO, PARTNER LAUNCH DESK)
  int _selectedMainTab = 0; // 0: BUSINESS, 1: FIN-PRO, 2: PARTNER LAUNCH DESK
  int _selectedBusinessSubTab =
      0; // 0: Standard Tiers, 1: ✦ Customizable Plan & Add-Ons
  int _selectedPartnerTab = 0; // 0: Investor Club, 1: Products & Ideas

  // Active optional capability add-ons
  final Set<String> _activeAddOns = {};
  final Map<String, int> _activeAddOnQuantities = {};
  final Map<String, bool> _activeAddOnIsAnnual = {};

  // Formats currency amounts with commas
  String _formatCurrency(int amount) {
    final str = amount.toString();
    if (str.length <= 3) return str;
    final last3 = str.substring(str.length - 3);
    final remaining = str.substring(0, str.length - 3);
    final formatted = remaining.replaceAllMapped(
      RegExp(r'(\d)(?=(\d\d)+$)'),
      (m) => '${m[1]},',
    );
    return '$formatted,$last3';
  }

  // Specifications and constraints for Optional Capability Add-ons
  static final Map<String, Map<String, dynamic>> _addOnSpecs = {
    'Extra Sub IDs': {
      'unit': 'user',
      'unitPlural': 'users',
      'monthlyRate': 199,
      'annualRate': 2388,
      'defaultQty': 1,
      'minQty': 1,
      'maxQty': 50,
      'step': 1,
      'isQuantifiable': true,
    },
    'Extra Branches': {
      'unit': 'branch',
      'unitPlural': 'branches',
      'monthlyRate': 399,
      'annualRate': 4788,
      'defaultQty': 1,
      'minQty': 1,
      'maxQty': 20,
      'step': 1,
      'isQuantifiable': true,
    },
    'Cloud Storage': {
      'unit': 'pack (50 GB)',
      'unitPlural': 'packs (50 GB)',
      'monthlyRate': 149,
      'annualRate': 1788,
      'defaultQty': 1,
      'minQty': 1,
      'maxQty': 20,
      'step': 1,
      'isQuantifiable': true,
    },
    'E-Way Bill Packs': {
      'unit': 'pack (500 APIs)',
      'unitPlural': 'packs (500 APIs)',
      'monthlyRate': 299,
      'annualRate': 299,
      'defaultQty': 1,
      'minQty': 1,
      'maxQty': 50,
      'step': 1,
      'isQuantifiable': true,
    },
    'Sales E-Invoice': {
      'unit': 'pack (500 APIs)',
      'unitPlural': 'packs (500 APIs)',
      'monthlyRate': 299,
      'annualRate': 299,
      'defaultQty': 1,
      'minQty': 1,
      'maxQty': 50,
      'step': 1,
      'isQuantifiable': true,
    },
    'Priority Support': {
      'unit': 'seat',
      'unitPlural': 'seats',
      'monthlyRate': 799,
      'annualRate': 9588,
      'defaultQty': 1,
      'minQty': 1,
      'maxQty': 1,
      'step': 1,
      'isQuantifiable': false,
    },
    'Advanced Analytics': {
      'unit': 'workspace',
      'unitPlural': 'workspaces',
      'monthlyRate': 599,
      'annualRate': 7188,
      'defaultQty': 1,
      'minQty': 1,
      'maxQty': 1,
      'step': 1,
      'isQuantifiable': false,
    },
    'Custom Domain Portals': {
      'unit': 'portal',
      'unitPlural': 'portals',
      'monthlyRate': 999,
      'annualRate': 11988,
      'defaultQty': 1,
      'minQty': 1,
      'maxQty': 1,
      'step': 1,
      'isQuantifiable': false,
    },
    'Employees (HR Headcount)': {
      'unit': 'employee',
      'unitPlural': 'employees',
      'monthlyRate': 60,
      'annualRate': 720,
      'defaultQty': 10,
      'minQty': 5,
      'maxQty': 500,
      'step': 5,
      'isQuantifiable': true,
    },
  };

  // Tier tracking for Upgrade logic:
  int _currentBusinessTier =
      5; // 1: Micro, 2: Starter, 3: Standard, 4: Growth, 5: Elite Suite (Active in screenshot)
  int _currentFinProTier =
      1; // 1: Solo (Active), 2: Firm (Top tier with Gold UI)
  int _finProTeamMembers = 3; // Stepper counter in Fin-Pro Firm
  int _currentInvestorTier =
      1; // 1: Basic Investor, 2: Pro Investor (Top tier with Gold UI)
  int _currentProductsTier =
      1; // 1: Monthly Innovator, 2: Yearly Founder (Top tier with Gold UI)

  // Scroll Controller & GlobalKeys for seamless section navigation
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _topHeaderKey = GlobalKey();
  final GlobalKey _activePlanKey = GlobalKey();
  final GlobalKey _upgradeTiersKey = GlobalKey();
  final GlobalKey _featuresComparisonKey = GlobalKey();
  final GlobalKey _billingHistoryKey = GlobalKey();

  int _selectedMobileTierIndex = 4; // 0..4 for Micro..Elite on mobile
  late final DateTime _offerEndTime;
  Timer? _countdownTimer;
  Duration _remainingTime = const Duration(days: 90);

  // Animated Blinking Offer Controller for macOS Tier Tabs
  late final AnimationController _blinkController;
  late final Animation<double> _blinkAnimation;

  @override
  void initState() {
    super.initState();
    // 90-day promotional discount countdown
    _offerEndTime = DateTime.now().add(const Duration(days: 90));
    _remainingTime = _offerEndTime.difference(DateTime.now());
    _countdownTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (!mounted) return;
      final diff = _offerEndTime.difference(DateTime.now());
      if (diff.isNegative) {
        timer.cancel();
        setState(() => _remainingTime = Duration.zero);
      } else {
        setState(() => _remainingTime = diff);
      }
    });

    // Blinking pulsing animation for tier tabs
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _blinkAnimation = CurvedAnimation(
      parent: _blinkController,
      curve: Curves.easeInOut,
    );

    // Load authoritative active subscription tier for logged-in user
    TokenService.getUserEmail().then((email) {
      if (email != null && email.isNotEmpty) {
        SubscriptionRepository.getBusinessSubscription(email).then((sub) {
          if (!mounted || sub == null) return;
          final planName = sub['plan_name']?.toString() ?? '';
          final tierNum = sub['tier_number'];
          int resolvedTier = _currentBusinessTier;
          if (tierNum is num) {
            resolvedTier = tierNum.toInt();
          } else if (planName.isNotEmpty) {
            final pLower = planName.toLowerCase();
            if (pLower.contains('elite')) {
              resolvedTier = 5;
            } else if (pLower.contains('growth') ||
                pLower.contains('premium')) {
              resolvedTier = 4;
            } else if (pLower.contains('standard')) {
              resolvedTier = 3;
            } else if (pLower.contains('starter')) {
              resolvedTier = 2;
            } else if (pLower.contains('micro')) {
              resolvedTier = 1;
            }
          }
          if (resolvedTier != _currentBusinessTier) {
            setState(() => _currentBusinessTier = resolvedTier);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _blinkController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToSection(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
        alignment: 0.05,
      );
    }
  }

  final List<_SubscriptionTierData> _tiers = const [
    _SubscriptionTierData(
      tierNumber: 1,
      topTag: '',
      name: 'Micro',
      headline:
          'Micro subscription for single-branch stores & small enterprises.',
      originalMonthlyPrice: '₹4,999',
      offerMonthlyPrice: '₹249',
      fullAnnualPrice: '₹2,988',
      discountTag: 'Save ₹2,011',
      icon: LucideIcons.store,
      features: [
        '1 Branch / Godown',
        '1,000 Sales Invoices & 1,000 Bills / year',
        '1,000 Active Stock SKUs',
        '100 Customers CRM & 50 Vendors',
        '1 GB Cloud Storage Tracker',
        'Full Billing & Purchases Dashboards',
        'POS Checkout (PDF Only) & Hold/Split Payments',
        'Custom Chart of Accounts & Item-wise Expenses',
      ],
      isCurrentPlan: false,
      billingSubtext: '(Equivalent to ₹249 per month)',
    ),
    _SubscriptionTierData(
      tierNumber: 2,
      topTag: '',
      name: 'Starter',
      headline: 'Ideal for emerging single-branch retail & growing SMBs.',
      originalMonthlyPrice: '₹9,999',
      offerMonthlyPrice: '₹583',
      fullAnnualPrice: '₹6,996',
      discountTag: 'Save ₹3,003',
      icon: LucideIcons.shieldCheck,
      features: [
        '2 Sub IDs / Roles & 1 Branch',
        '5,000 Invoices & 5,000 Bills / year',
        '5,000 Active Stock SKUs & 1,000 Customers',
        '2 Staff (HR Profiles, Attendance & Shifts)',
        'Live E-Invoicing (5/day) & E-Way Bills (2/day)',
        'P&L Statements, GST Day Book & Tax Summary',
        '5 GB Cloud Storage & Monthly Auto-Backup',
        'POS 1 Counter Thermal Printing (1 Format)',
      ],
      isCurrentPlan: false,
      billingSubtext: '(Equivalent to ₹583 per month)',
    ),
    _SubscriptionTierData(
      tierNumber: 3,
      topTag: 'RECOMMENDED',
      name: 'Standard',
      headline:
          'Designed for multi-branch retail, full PO workflows & automated compliance.',
      originalMonthlyPrice: '₹15,999',
      offerMonthlyPrice: '₹899',
      fullAnnualPrice: '₹10,788',
      discountTag: 'Save ₹5,211',
      icon: LucideIcons.ribbon,
      features: [
        '5 Sub IDs / Roles & 2 Branches (Toggle)',
        '10,000 Invoices & 10,000 Bills / year',
        '10,000 Active Stock SKUs & 5,000 Customers',
        '5 Staff (HR Database & Automated Payroll)',
        'Live E-Invoicing (10/day) & E-Way Bills (3/day)',
        'Full Statements (P&L + Balance Sheet) & BRS',
        'Delivery Challan & Loyalty Points Tracking',
        '10 GB Cloud Storage & Weekly Auto-Backup',
        'POS 2 Counters (2 Thermal Formats)',
        '1 Godown / Warehouse & Price Lists',
      ],
      isCurrentPlan: false,
      billingCycleText: 'Billed annually at ₹10,788 / yr',
      billingSubtext: '(Equivalent to ₹899 per month)',
    ),
    _SubscriptionTierData(
      tierNumber: 4,
      topTag: 'SCALING SMB',
      name: 'Growth',
      headline: 'Built for scaling businesses and multi-site operations.',
      originalMonthlyPrice: '₹24,999',
      offerMonthlyPrice: '₹1,499',
      fullAnnualPrice: '₹17,988',
      discountTag: 'Save ₹7,011',
      icon: LucideIcons.zap,
      features: [
        '10 Sub IDs / Roles & 5 Branches (Toggle)',
        '25,000 Invoices & 25,000 Bills / year',
        '50,000 Products & 15,000 Customers',
        '25 Staff (Advanced HR & Payroll)',
        'Live E-Invoicing (20/day) & E-Way Bills (5/day)',
        '5 Godowns & Multi-Tier Landed Cost',
        'API & Webhooks Access',
        '20 GB Cloud Storage & Daily Auto-Backup',
        'POS 5 Counters + Basic Kiosk Mode',
      ],
      isCurrentPlan: false,
      billingSubtext: '(Equivalent to ₹1,499 per month)',
    ),
    _SubscriptionTierData(
      tierNumber: 5,
      topTag: 'TIER 5: ELITE (₹2,499/MO)',
      name: 'Elite',
      headline: 'Absolute control for national distribution networks.',
      originalMonthlyPrice: '₹39,999',
      offerMonthlyPrice: '₹2,499',
      fullAnnualPrice: '₹29,988',
      discountTag: 'Save ₹10,011',
      icon: LucideIcons.crown,
      features: [
        '20 Sub IDs / Roles & 15 Branches',
        '100,000 Invoices & 100,000 Bills / year',
        'Unlimited Active Stock SKUs & 25,000 Customers',
        '100 Staff (HR & Full Sync Payroll)',
        'Live E-Invoicing (30/day) & E-Way Bills (10/day)',
        '10 Godowns & Full White-Labeling',
        '50 GB Cloud Storage & Daily Auto-Backup',
        'POS 15 Counters + Customizable Kiosk Mode',
      ],
      isCurrentPlan: true,
      isTopTier: true,
      billingSubtext: '(Equivalent to ₹2,499 per month)',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 950;
    final isDesktop =
        !isMobile ||
        screenWidth >= 950 ||
        AppColors.isDesktopPlatform(context);
    final paddingVal = isMobile ? 16.0 : 32.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.all(paddingVal),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (Navigator.canPop(context)) ...[
                InkWell(
                  onTap: () => Navigator.of(context).maybePop(),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.arrowLeft,
                          size: 14,
                          color: Color(0xFF475569),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Back',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              // ─── 1. TOP HEADER (Subscription & Billing with Credit Card Icon & Cycle Pill) ───
              Container(key: _topHeaderKey, child: _buildTopHeader(isMobile)),
            SizedBox(height: isMobile ? 14 : 18),

              // ─── 2. ACTIVE PLAN HERO BANNER (Dark green color long tab) ───
              Container(
                key: _activePlanKey,
                child: _buildActivePlanBanner(isMobile),
              ),
              SizedBox(height: isMobile ? 12 : 16),

              // ─── TRIAL PERIOD BANNER (All Features Unlocked) ───
              _buildTrialPeriodBanner(isMobile),
              SizedBox(height: isMobile ? 18 : 24),

              // ─── BUSINESS SECTION (Standard Tiers + Customizable Plan Builder) ───
              _buildBusinessSection(isMobile),
            const SizedBox(height: 36),

              // ─── BILLING & STATEMENT HISTORY ───
              Container(
                key: _billingHistoryKey,
                child: _buildBillingHistorySection(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 1. TOP HEADER: Subscription & Billing + Cycle Pill
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTopHeader(bool isMobile) {
    final titleSection = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: isMobile ? 36 : 40,
          height: isMobile ? 36 : 40,
          decoration: BoxDecoration(
            color: _darkForestGreen,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Icon(
              LucideIcons.creditCard,
              color: Colors.white,
              size: isMobile ? 18 : 21,
            ),
          ),
        ),
        SizedBox(width: isMobile ? 10 : 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Subscription & Billing',
                style: GoogleFonts.inter(
                  fontSize: isMobile ? 21 : 26,
                  fontWeight: FontWeight.w800,
                  color: _darkForestGreen,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Manage your active workspace tier, features access, and transaction statements.',
                style: GoogleFonts.inter(
                  fontSize: isMobile ? 12 : 13,
                  color: const Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );

    final billingCyclePill = Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
      decoration: BoxDecoration(
        color: _lightMintGreen,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _mintBorder, width: 1.0),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Annual Billing Cycle',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _darkForestGreen,
              ),
            ),
            const SizedBox(width: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
              decoration: BoxDecoration(
                color: _darkForestGreen,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'ACTIVE',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [titleSection, const SizedBox(height: 12), billingCyclePill],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleSection),
        const SizedBox(width: 16),
        billingCyclePill,
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MACOS SOFT UI BENTO HERO
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMacOsBentoHero(bool isMobile) {
    String activePlanName;
    String activePlanDesc;
    String activeRenewalAmount;

    if (_selectedMainTab == 0) {
      final activeTierData = _tiers.firstWhere(
        (t) => t.tierNumber == _currentBusinessTier,
        orElse: () => _tiers.first,
      );
      activePlanName = activeTierData.name;
      activePlanDesc =
          'Configured with high-performance ERP pipelines under the ${activeTierData.name} tier.';
      activeRenewalAmount = '${activeTierData.fullAnnualPrice} + GST';
    } else if (_selectedMainTab == 1) {
      final isFirm = _currentFinProTier == 2;
      activePlanName = isFirm ? 'Fin-Pro Firm' : 'Fin-Pro Solo';
      activePlanDesc = isFirm
          ? 'Multi-client auditing, team collaboration, and direct API sandbox access.'
          : 'Solo practitioner client ledgers and direct audit verification logs.';
      activeRenewalAmount = isFirm ? '₹17,988 + GST' : '₹9,588 + GST';
    } else {
      if (_selectedPartnerTab == 0) {
        final isPro = _currentInvestorTier == 2;
        activePlanName = isPro ? 'Pro Investor' : 'Basic Investor';
        activePlanDesc = isPro
            ? 'Full access to 50 curated pitches, interactive deal rooms, and consultations.'
            : 'Access to 20 curated startup pitches and direct founder contact channels.';
        activeRenewalAmount = isPro ? '₹23,988 + GST' : '₹11,988 + GST';
      } else {
        final isYearly = _currentProductsTier == 2;
        activePlanName = isYearly ? 'Yearly Founder' : 'Monthly Innovator';
        activePlanDesc = isYearly
            ? 'Annual sovereign tier with lifetime fee freeze, unlimited pitches, and gala entry.'
            : 'Monthly access for founders seeking foundational product testing.';
        activeRenewalAmount = isYearly ? '₹4,999 + GST' : '₹499 + GST';
      }
    }

    return MacOsSoftUiBentoHero(
      margin: EdgeInsets.zero,
      title: 'Enterprise Subscription & Licensing',
      mainValue: activePlanName,
      subtitle: activePlanDesc,
      badgeText: 'ANNUAL BILLING',
      badgeIcon: LucideIcons.sparkles,
      isMobile: isMobile,
      chips: [
        MacOsBentoHeroChip(
          label: 'Renewal Amount',
          value: activeRenewalAmount,
          icon: LucideIcons.creditCard,
          accentColor: const Color(0xFF166534),
        ),
        MacOsBentoHeroChip(
          label: 'Next Renewal',
          value: '12 Jul 2027',
          icon: LucideIcons.calendar,
          accentColor: const Color(0xFF2563EB),
        ),
        MacOsBentoHeroChip(
          label: 'Special Offer',
          value: '${_remainingTime.inDays} Days Left',
          icon: LucideIcons.timer,
          accentColor: const Color(0xFFD97706),
        ),
      ],
      trailingAction: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton.icon(
            onPressed: () {
              Scrollable.ensureVisible(
                _billingHistoryKey.currentContext ?? context,
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeInOutCubic,
              );
            },
            icon: const Icon(LucideIcons.fileText, size: 13),
            label: const Text(
              'Invoices',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF166534),
              side: const BorderSide(color: Color(0xFFBBF7D0)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () {
              Scrollable.ensureVisible(
                _upgradeTiersKey.currentContext ?? context,
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeInOutCubic,
              );
            },
            icon: const Icon(LucideIcons.arrowUpRight, size: 13),
            label: const Text(
              'Upgrade Tier',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 2. ACTIVE PLAN HERO BANNER: Elite Suite (Dark Forest Green)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildActivePlanBanner(bool isMobile) {
    String activePlanName;
    String activePlanDesc;
    String activeRenewalAmount;

    if (_selectedMainTab == 0) {
      final activeTierData = _tiers.firstWhere(
        (t) => t.tierNumber == _currentBusinessTier,
        orElse: () => _tiers.first,
      );
      activePlanName = activeTierData.name;
      activePlanDesc =
          'Your workspace is configured with high-performance ERP pipelines under the ${activeTierData.name} tier.';
      activeRenewalAmount = '${activeTierData.fullAnnualPrice} + GST';
    } else if (_selectedMainTab == 1) {
      final isFirm = _currentFinProTier == 2;
      activePlanName = isFirm ? 'Fin-Pro Firm' : 'Fin-Pro Solo';
      activePlanDesc = isFirm
          ? 'Your practice is equipped with multi-client auditing, collaborative team management, and direct API sandbox access.'
          : 'Your practice is equipped with solo practitioner client ledgers and direct audit verification logs.';
      activeRenewalAmount = isFirm ? '₹17,988 + GST' : '₹9,588 + GST';
    } else {
      if (_selectedPartnerTab == 0) {
        final isPro = _currentInvestorTier == 2;
        activePlanName = isPro ? 'Pro Investor' : 'Basic Investor';
        activePlanDesc = isPro
            ? 'Your desk has full access to 50 curated pitches, interactive deal rooms, and 1-on-1 consultations.'
            : 'Your desk has access to 20 curated startup pitches and direct founder contact channels.';
        activeRenewalAmount = isPro ? '₹23,988 + GST' : '₹11,988 + GST';
      } else {
        final isYearly = _currentProductsTier == 2;
        activePlanName = isYearly ? 'Yearly Founder' : 'Monthly Innovator';
        activePlanDesc = isYearly
            ? 'Annual sovereign tier with lifetime fee freeze, unlimited pitches, and VIP gala entry.'
            : 'Monthly access for founders seeking foundational product testing.';
        activeRenewalAmount = isYearly ? '₹4,999 + GST' : '₹499 + GST';
      }
    }

    final leftPart = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Center(
            child: Icon(LucideIcons.sparkles, color: Colors.white, size: 22),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'ACTIVE PLAN: ',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white70,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    activePlanName,
                    style: GoogleFonts.inter(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                activePlanDesc,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: Colors.white.withValues(alpha: 0.82),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final rightBox = Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 20,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: isMobile
            ? MainAxisAlignment.spaceAround
            : MainAxisAlignment.start,
        children: [
          isMobile
              ? Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'NEXT RENEWAL',
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white60,
                          letterSpacing: 0.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '12 Jul 2027',
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'NEXT RENEWAL',
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white60,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '12 Jul 2027',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
          Container(
            width: 1,
            height: 28,
            color: Colors.white24,
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 18),
          ),
          isMobile
              ? Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'RENEWAL AMOUNT',
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white60,
                          letterSpacing: 0.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        activeRenewalAmount,
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'RENEWAL AMOUNT',
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white60,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      activeRenewalAmount,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 22,
        vertical: 18,
      ),
      decoration: BoxDecoration(
        color: _darkForestGreen,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _darkForestGreen.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [leftPart, const SizedBox(height: 16), rightBox],
            )
          : Row(
              children: [
                Expanded(child: leftPart),
                const SizedBox(width: 20),
                rightBox,
              ],
            ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 3. UPGRADE WORKSPACE TIER SECTION TITLE
  // ═══════════════════════════════════════════════════════════════
  Widget _buildUpgradeSectionHeader([
    String title = 'Upgrade Workspace Tier',
    bool isMobile = false,
  ]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: isMobile ? 18 : 22,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF0F172A),
          letterSpacing: -0.4,
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 2. FIVE SUBSCRIPTION CARDS (Strict Identical Height & Layout Uniformity)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTierCards([bool isMobile = false]) {
    final days = _remainingTime.inDays;
    final hours = _remainingTime.inHours % 24;
    final mins = _remainingTime.inMinutes % 60;

    final cards = _tiers
        .map(
          (tier) => _buildSingleSubscriptionCard(
            tier: tier,
            activeTierNumber: _currentBusinessTier,
            onUpgrade: (newTier) {
              setState(() => _currentBusinessTier = newTier);
            },
            days: days,
            hours: hours,
            mins: mins,
          ),
        )
        .toList();

    if (isMobile) {
      final safeIdx = _selectedMobileTierIndex.clamp(0, _tiers.length - 1);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: List.generate(_tiers.length, (i) {
                final tier = _tiers[i];
                final isSelected = i == safeIdx;
                final isCurrent = tier.tierNumber == _currentBusinessTier;
                return Padding(
                  padding: EdgeInsets.only(right: i == _tiers.length - 1 ? 0 : 8),
                  child: InkWell(
                    onTap: () => setState(() => _selectedMobileTierIndex = i),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? _darkForestGreen
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? _darkForestGreen
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            tier.name,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF334155),
                            ),
                          ),
                          if (isCurrent) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFF4ADE80)
                                    : const Color(0xFF16A34A),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 14),
          cards[safeIdx],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Responsive horizontal scroll guard on smaller desktop window sizes (< 1440px) to avoid overflow
        if (constraints.maxWidth < 1440) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 1440),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: cards
                      .map(
                        (c) => SizedBox(
                          width: 276,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 12.0),
                            child: c,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
          );
        }

        // Full width desktop: 5 cards side-by-side with strict identical height
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cards
                .map(
                  (c) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6.0),
                      child: c,
                    ),
                  ),
                )
                .toList(),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // BUSINESS TIER CARD (Exactly matching images)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildBusinessTierCard({
    required _SubscriptionTierData tier,
    required int activeTierNumber,
    required ValueChanged<int> onUpgrade,
  }) {
    final days = _remainingTime.inDays;
    final hours = _remainingTime.inHours % 24;
    final mins = _remainingTime.inMinutes % 60;
    return _buildSingleSubscriptionCard(
      tier: tier,
      activeTierNumber: activeTierNumber,
      onUpgrade: onUpgrade,
      days: days,
      hours: hours,
      mins: mins,
    );
  }

  Widget _buildFourTierCards([bool isMobile = false]) =>
      _buildTierCards(isMobile);

  // ═══════════════════════════════════════════════════════════════
  // INDIVIDUAL SUBSCRIPTION CARD (Enterprise SaaS Aesthetic)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildSingleSubscriptionCard({
    required _SubscriptionTierData tier,
    required int activeTierNumber,
    required ValueChanged<int> onUpgrade,
    required int days,
    required int hours,
    required int mins,
  }) {
    final int tierNum = tier.tierNumber;
    final bool isTier1 = tierNum == 1;
    final bool isTier2 = tierNum == 2;
    final bool isTier3 = tierNum == 3;
    final bool isTier4 = tierNum == 4;
    final bool isTier5 = tierNum == 5;
    final bool isCurrent = tierNum == activeTierNumber;
    final bool isGold = tier.isTopTier;

    // Distinct Tier Accents & Color Themes
    final Color accentColor = isGold
        ? const Color(0xFFB45309) // Rich Warm Gold / Amber for top tiers
        : (isTier1
              ? const Color(0xFF0F766E) // Pine Green / Teal (Micro)
              : (isTier2
                    ? const Color(0xFF16A34A) // Clean Green (Starter)
                    : (isTier3
                          ? const Color(
                              0xFF2563EB,
                            ) // Vibrant Royal Blue (Standard)
                          : (isTier4
                                ? const Color(
                                    0xFF0284C7,
                                  ) // Cyan / Sky Blue (Growth)
                                : const Color(0xFFB45309)))));

    // Gold UI ONLY for higher plan (All Top Tiers)!
    // Currently active plan is normally highlighted (Clean Brand Green, ZERO gold)
    final Color cardBorderColor = isGold
        ? const Color(0xFFD4AF37) // Luxury Gold border ONLY for top tiers
        : (isCurrent
              ? _darkForestGreen // Normally highlighted for active plan
              : (isTier3
                    ? const Color(0xFF2563EB) // Royal Blue border
                    : const Color(0xFFE2E8F0)));

    final double borderWidth = isGold
        ? 2.4
        : (isCurrent ? 2.0 : (isTier3 ? 1.8 : 1.2));

    final List<BoxShadow> cardShadow = isGold
        ? [
            BoxShadow(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.28),
              blurRadius: 24,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ]
        : (isCurrent
              ? [
                  BoxShadow(
                    color: _darkForestGreen.withValues(alpha: 0.15),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : (isTier3
                    ? [
                        BoxShadow(
                          color: const Color(
                            0xFF2563EB,
                          ).withValues(alpha: 0.14),
                          blurRadius: 22,
                          offset: const Offset(0, 6),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]));

    return Container(
      decoration: BoxDecoration(
        color: isGold
            ? const Color(
                0xFFFFFDF5,
              ) // Luxury Gold background ONLY for top tiers
            : (isCurrent ? const Color(0xFFF9FDF9) : Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorderColor, width: borderWidth),
        boxShadow: cardShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // ─── 1. TOP PILL BADGE (Aligned across all cards) ───
            Container(
              height: 28,
              alignment: Alignment.centerLeft,
              child: _buildTierTopBadge(tier, isCurrent),
            ),
            const SizedBox(height: 14),

            // ─── 2. TIER ICON & TOP-RIGHT DISCOUNT TAG ───
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  _buildTierIcon(tier, accentColor, isCurrent),
                  const Spacer(),
                  _buildDiscountTag(tier, isCurrent),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ─── 3. TIER NAME (Identical height for all cards) ───
            Container(
              height: 28,
              alignment: Alignment.centerLeft,
              child: Text(
                tier.name,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isGold
                      ? const Color(0xFF78350F)
                      : const Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 6),

            // ─── 4. TIER HEADLINE (Strict identical 42px height for all cards) ───
            SizedBox(
              height: 42,
              child: Text(
                tier.headline,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF64748B),
                  height: 1.35,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              height: 32,
              alignment: Alignment.centerLeft,
              child: _buildBlinkingOfferButton(
                tier,
                days,
                hours,
                mins,
                isCurrent,
              ),
            ),
            const SizedBox(height: 8),

            // ─── 5. PRICING CONTAINER (Identical height & padding across all cards) ───
            _buildPricingBox(tier, isCurrent),
            const SizedBox(height: 14),

            // ─── OPTIONAL EXTRA WIDGET (e.g. Stepper in Fin-Pro Firm) ───
            if (tier.extraWidget != null) ...[
              tier.extraWidget!,
              const SizedBox(height: 14),
            ],

            // ─── 6. ACTION CTA BUTTON (Strict 44px height across all cards) ───
            _buildCtaButton(
              tier: tier,
              accentColor: accentColor,
              activeTierNumber: activeTierNumber,
              onUpgrade: onUpgrade,
            ),
            const SizedBox(height: 20),

            // ─── 7. WHAT'S INCLUDED HEADER (Starts on identical horizontal axis) ───
            Text(
              "WHAT'S INCLUDED",
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: isGold
                    ? const Color(0xFF92400E)
                    : const Color(0xFF64748B),
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),

            // ─── 8. FEATURES LIST (Checklist with clean theme icons & standard line-height) ───
            ...tier.features.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 9.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 17,
                      height: 17,
                      margin: const EdgeInsets.only(top: 2),
                      decoration: BoxDecoration(
                        color: isGold
                            ? const Color(0xFFFEF3C7)
                            : (isCurrent
                                  ? const Color(0xFFECFDF5)
                                  : accentColor.withValues(alpha: 0.12)),
                        border: isGold
                            ? Border.all(
                                color: const Color(0xFFFDE68A),
                                width: 1.0,
                              )
                            : (isCurrent
                                  ? Border.all(
                                      color: const Color(0xFFA7F3D0),
                                      width: 1.0,
                                    )
                                  : null),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          LucideIcons.check,
                          size: 10.5,
                          color: isGold
                              ? const Color(0xFFB45309)
                              : (isCurrent ? _darkForestGreen : accentColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        f,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF334155),
                          height: 1.35,
                        ),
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
  }

  // ═══════════════════════════════════════════════════════════════
  // ANIMATED BLINKING OFFER BUTTON FOR macOS TIER TABS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildBlinkingOfferButton(
    _SubscriptionTierData tier,
    int days,
    int hours,
    int mins,
    bool isCurrent,
  ) {
    return AnimatedBuilder(
      animation: _blinkAnimation,
      builder: (context, child) {
        final double t = _blinkAnimation.value;
        // Gold UI for all Top Tiers (always gold)!
        final bool isGold = tier.isTopTier;
        final bool isTier4 = tier.tierNumber == 4;
        final bool isTier3 = tier.tierNumber == 3;
        final bool isTier2 = tier.tierNumber == 2;

        final Color baseColor = isGold
            ? const Color(0xFFB45309)
            : (isCurrent
                  ? _darkForestGreen
                  : (isTier3
                        ? const Color(0xFF1D4ED8)
                        : (isTier4
                              ? const Color(0xFF0284C7)
                              : (isTier2
                                    ? const Color(0xFF0F766E)
                                    : const Color(0xFF334155)))));

        final Color glowColor = isGold
            ? const Color(0xFFF59E0B)
            : (isCurrent
                  ? const Color(0xFF10B981)
                  : (isTier3
                        ? const Color(0xFF3B82F6)
                        : (isTier2
                              ? const Color(0xFF14B8A6)
                              : const Color(0xFF64748B))));

        final Color dotColor = isGold
            ? const Color(0xFFEA580C)
            : (isCurrent
                  ? const Color(0xFF059669)
                  : (isTier3
                        ? const Color(0xFF2563EB)
                        : const Color(0xFFEF4444)));

        return Tooltip(
          message: 'Special Promotional Discount Active • ${tier.discountTag}',
          child: Transform.scale(
            scale: 1.0 + 0.025 * t,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isGold
                      ? [
                          Color.lerp(
                            const Color(0xFFFFFBEB),
                            const Color(0xFFFEF3C7),
                            t,
                          )!,
                          Color.lerp(
                            const Color(0xFFFDE68A),
                            const Color(0xFFFCD34D),
                            t,
                          )!,
                        ]
                      : (isTier3
                            ? [
                                Color.lerp(
                                  const Color(0xFFEFF6FF),
                                  const Color(0xFFDBEAFE),
                                  t,
                                )!,
                                Color.lerp(
                                  const Color(0xFFBFDBFE),
                                  const Color(0xFF93C5FD),
                                  t,
                                )!,
                              ]
                            : [
                                Color.lerp(
                                  const Color(0xFFF0FDF4),
                                  const Color(0xFFDCFCE7),
                                  t,
                                )!,
                                Color.lerp(
                                  const Color(0xFFBBF7D0),
                                  const Color(0xFF86EFAC),
                                  t,
                                )!,
                              ]),
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Color.lerp(
                    baseColor.withValues(alpha: 0.45),
                    baseColor,
                    t,
                  )!,
                  width: 1.1 + 0.3 * t,
                ),
                boxShadow: [
                  BoxShadow(
                    color: glowColor.withValues(alpha: 0.22 + 0.38 * t),
                    blurRadius: 4 + 7 * t,
                    spreadRadius: 0.6 * t,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Blinking live pulse dot
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: dotColor.withValues(alpha: 0.3 + 0.7 * t),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: dotColor.withValues(alpha: 0.5 * t),
                            blurRadius: 3 * t,
                            spreadRadius: 0.8 * t,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(LucideIcons.flame, size: 11.5, color: baseColor),
                    const SizedBox(width: 4),
                    Text(
                      'Offer • ${days}d left',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: baseColor,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      LucideIcons.sparkles,
                      size: 9.5,
                      color: baseColor.withValues(alpha: 0.4 + 0.6 * t),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTierTopBadge(_SubscriptionTierData tier, bool isCurrent) {
    if (isCurrent) {
      if (tier.isTopTier) {
        // Gold badge for active top tier (Elite always stays gold!)
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFD97706), Color(0xFFB45309)],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD97706).withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.crown,
                  size: 12,
                  color: Color(0xFFFEF3C7),
                ),
                const SizedBox(width: 5),
                Text(
                  'CURRENTLY ACTIVE PLAN',
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
        );
      }

      // Normally highlighted badge for active non-top plan (Clean green checkmark, NO gold)
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
        decoration: BoxDecoration(
          color: _darkForestGreen,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _darkForestGreen.withValues(alpha: 0.28),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.checkCheck, size: 12, color: Colors.white),
              const SizedBox(width: 5),
              Text(
                'CURRENTLY ACTIVE PLAN',
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Gold UI for all top tiers (Tier 5 Elite, Fin-Pro Firm, Pro Investor, Yearly Founder)
    if (tier.isTopTier) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFD97706), Color(0xFFB45309)],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFD97706).withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.crown, size: 12, color: Color(0xFFFEF3C7)),
              const SizedBox(width: 5),
              Text(
                tier.topTag.isNotEmpty && tier.topTag != 'CURRENTLY ACTIVE PLAN'
                    ? tier.topTag
                    : 'ELITE ENTERPRISE',
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (tier.tierNumber == 3) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
        decoration: BoxDecoration(
          color: const Color(0xFF2563EB),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2563EB).withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.sparkles, size: 12, color: Colors.white),
              const SizedBox(width: 5),
              Text(
                tier.topTag.isNotEmpty ? tier.topTag : 'RECOMMENDED',
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (tier.tierNumber == 4) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F9FF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFBAE6FD)),
        ),
        child: Text(
          tier.topTag.isNotEmpty ? tier.topTag : 'SCALING SMB',
          style: GoogleFonts.inter(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0284C7),
            letterSpacing: 0.6,
          ),
        ),
      );
    }

    if (tier.tierNumber == 2) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFBBF7D0)),
        ),
        child: Text(
          tier.topTag.isNotEmpty ? tier.topTag : 'GROWING SMB',
          style: GoogleFonts.inter(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF16A34A),
            letterSpacing: 0.6,
          ),
        ),
      );
    }

    // Tier 1 (Starter / Solo / Micro)
    if (tier.topTag.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Text(
          tier.topTag,
          style: GoogleFonts.inter(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF475569),
            letterSpacing: 0.6,
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildTierIcon(
    _SubscriptionTierData tier,
    Color accentColor,
    bool isCurrent,
  ) {
    final bool isGold = tier.isTopTier;
    final bool isTier3 = tier.tierNumber == 3;
    final bool isTier2 = tier.tierNumber == 2;

    // Gold UI for all top tiers!
    final Color bgColor = isGold
        ? const Color(0xFFFEF3C7) // Luxury Gold background for top tiers
        : (isCurrent
              ? const Color(0xFFECFDF5) // Clean mint for active plan
              : (isTier3
                    ? const Color(0xFFEFF6FF)
                    : (isTier2
                          ? const Color(0xFFF0FDFA)
                          : const Color(0xFFF1F5F9))));

    final Color borderColor = isGold
        ? const Color(0xFFD4AF37) // Gold border for top tiers
        : (isCurrent
              ? const Color(0xFFA7F3D0) // Emerald border for active plan
              : (isTier3
                    ? const Color(0xFFBFDBFE)
                    : (isTier2
                          ? const Color(0xFF99F6E4)
                          : const Color(0xFFCBD5E1))));

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: isGold || isCurrent ? 1.5 : 1.2,
        ),
        boxShadow: isGold
            ? [
                BoxShadow(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : (isCurrent
                  ? [
                      BoxShadow(
                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null),
      ),
      child: Center(
        child: Icon(
          tier.icon,
          size: 20,
          color: isGold
              ? const Color(0xFFB45309) // Gold icon for top tiers
              : (isCurrent ? _darkForestGreen : accentColor),
        ),
      ),
    );
  }

  Widget _buildDiscountTag(_SubscriptionTierData tier, bool isCurrent) {
    final bool isGold = tier.isTopTier;
    final bool isTier3 = tier.tierNumber == 3;
    final bool isTier2 = tier.tierNumber == 2;

    // Gold tag for top tiers
    final Color bgColor = isGold
        ? const Color(0xFFFEF3C7)
        : (isCurrent
              ? const Color(0xFFECFDF5)
              : (isTier3
                    ? const Color(0xFFEFF6FF)
                    : (isTier2
                          ? const Color(0xFFF0FDFA)
                          : const Color(0xFFF1F5F9))));

    final Color textColor = isGold
        ? const Color(0xFF78350F)
        : (isCurrent
              ? const Color(0xFF065F46)
              : (isTier3
                    ? const Color(0xFF2563EB)
                    : (isTier2
                          ? const Color(0xFF0D9488)
                          : const Color(0xFF475569))));

    final Color borderColor = isGold
        ? const Color(0xFFD4AF37)
        : (isCurrent
              ? const Color(0xFFA7F3D0)
              : (isTier3
                    ? const Color(0xFFBFDBFE)
                    : (isTier2
                          ? const Color(0xFFCCFBF1)
                          : const Color(0xFFE2E8F0))));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor, width: isGold ? 1.3 : 1.0),
      ),
      child: Text(
        tier.discountTag,
        style: GoogleFonts.inter(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: textColor,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildPricingBox(_SubscriptionTierData tier, bool isCurrent) {
    // Gold pricing box for top tiers (always gold)! Active non-top plan is clean neutral (ZERO gold)
    final bool isGold = tier.isTopTier;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: isGold ? const Color(0xFFFFFDF0) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isGold ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0),
          width: isGold ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Strikethrough monthly price
          Text(
            '${tier.originalMonthlyPrice}/mo',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF94A3B8),
              decoration: TextDecoration.lineThrough,
              decorationColor: const Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 2),

          // Large bold monthly offer price
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  tier.offerMonthlyPrice,
                  style: GoogleFonts.inter(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: isGold
                        ? const Color(0xFF78350F)
                        : const Color(0xFF0F172A),
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '/ mo',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 3),

          // Billed annually at ₹X / yr
          Text(
            tier.billingCycleText ??
                'Billed annually at ${tier.fullAnnualPrice} / yr',
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),

          // Price per organization, billed annually
          Text(
            tier.billingSubtext ?? 'Price per organization, billed annually',
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCtaButton({
    required _SubscriptionTierData tier,
    required Color accentColor,
    required int activeTierNumber,
    required ValueChanged<int> onUpgrade,
  }) {
    final int tierNum = tier.tierNumber;
    final bool isCurrent = tierNum == activeTierNumber;

    if (isCurrent) {
      if (tier.isTopTier) {
        // Elite plan active CTA button - Gold themed!
        return Container(
          height: 44,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.25),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  LucideIcons.checkCheck,
                  size: 16,
                  color: Color(0xFF78350F),
                ),
                const SizedBox(width: 7),
                Text(
                  'Currently Active Plan',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF78350F),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      // Normally highlighted button for currently active non-top plan (Clean green checkmark, NO gold)
      return Container(
        height: 44,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFA7F3D0), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10B981).withValues(alpha: 0.12),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                LucideIcons.checkCheck,
                size: 16,
                color: Color(0xFF065F46),
              ),
              const SizedBox(width: 7),
              Text(
                'Currently Active Plan',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF065F46),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final bool isGold = tier.isTopTier;
    return SizedBox(
      height: 44,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () => _showPlanUpgradeDialog(tier, onUpgrade),
        style: ElevatedButton.styleFrom(
          backgroundColor: isGold ? const Color(0xFFB45309) : accentColor,
          foregroundColor: Colors.white,
          elevation: isGold || tier.tierNumber == 3 ? 2 : 0,
          shadowColor: isGold
              ? const Color(0xFFD4AF37).withValues(alpha: 0.4)
              : (tier.tierNumber == 3
                    ? accentColor.withValues(alpha: 0.35)
                    : null),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Upgrade Plan',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(LucideIcons.arrowRight, size: 14, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }

  void _showPlanUpgradeDialog(
    _SubscriptionTierData tier,
    ValueChanged<int> onUpgrade,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(tier.icon, size: 20, color: const Color(0xFF0F172A)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Upgrade Plan - ${tier.name}',
                style: GoogleFonts.inter(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Upgrade your workspace to access all capabilities under ${tier.name}. Instant activation with prorated billing.',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: const Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Monthly Rate:',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      Text(
                        '${tier.offerMonthlyPrice} / mo',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Billing Cycle:',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      Text(
                        tier.billingCycleText ?? '${tier.fullAnnualPrice} / yr',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: const Color(0xFF64748B)),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _currentBusinessTier = tier.tierNumber;
              });
              onUpgrade(tier.tierNumber);
              final messenger = ScaffoldMessenger.of(context);
              messenger.hideCurrentSnackBar();
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    'Successfully upgraded to ${tier.name}!',
                    style: GoogleFonts.inter(),
                  ),
                  backgroundColor: const Color(0xFF135029),
                  behavior: SnackBarBehavior.floating,
                  width: 420,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF135029),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Confirm Upgrade to ${tier.name}',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrialPeriodBanner(bool isMobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 20,
        vertical: isMobile ? 12 : 14,
      ),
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 640;
          final badge = Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: const Text(
              'Elite Suite Active',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF166534),
              ),
            ),
          );

          final info = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.sparkles,
                  size: 18,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Trial Period — All Features Unlocked',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            '4 DAYS DURATION',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Try every Business module & Elite feature free for 4 days. Automatically switches to Free Plan when ended.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                info,
                const SizedBox(height: 10),
                badge,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 16),
              badge,
            ],
          );
        },
      ),
    );
  }

  Widget _buildMainTabSelector([bool isMobile = false]) {
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Container(
          padding: EdgeInsets.all(isMobile ? 4 : 5),
          decoration: BoxDecoration(
            color: const Color(0xFFEAFAE3), // Soft mint green background
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFFD1F2C2), width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMainTabItem(
                index: 0,
                label: 'BUSINESS',
                icon: LucideIcons.shieldCheck,
                activeColor: _darkForestGreen,
                isMobile: isMobile,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainTabItem({
    required int index,
    required String label,
    required IconData icon,
    required Color activeColor,
    Gradient? activeGradient,
    bool isMobile = false,
  }) {
    final bool isSelected = _selectedMainTab == index;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedMainTab = index;
        });
      },
      borderRadius: BorderRadius.circular(26),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 14 : 20,
          vertical: isMobile ? 8 : 10,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? (activeGradient == null ? activeColor : null)
              : Colors.transparent,
          gradient: isSelected ? activeGradient : null,
          borderRadius: BorderRadius.circular(26),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color:
                        (activeGradient != null
                                ? const Color(0xFF0F5132)
                                : activeColor)
                            .withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: isMobile ? 14 : 15,
              color: isSelected ? Colors.white : const Color(0xFF1E3A2B),
            ),
            SizedBox(width: isMobile ? 6 : 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: isMobile ? 11.5 : 12.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                color: isSelected ? Colors.white : const Color(0xFF1E3A2B),
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // BUSINESS SECTION (Standard 5 Tiers + Customizable Plan Builder)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildBusinessSection(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sub-selector tabs: [ Standard Tiers ] [ ✦ Customizable Plan & Add-Ons ]
        Center(
          child: isMobile
              ? Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    _buildBusinessSubTab(
                      index: 0,
                      label: 'Standard Tiers',
                      icon: LucideIcons.layers,
                      isMobile: isMobile,
                    ),
                    _buildBusinessSubTab(
                      index: 1,
                      label: '✦ Customizable Plan & Add-Ons',
                      icon: LucideIcons.sliders,
                      isMobile: isMobile,
                    ),
                  ],
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildBusinessSubTab(
                        index: 0,
                        label: 'Standard Tiers',
                        icon: LucideIcons.layers,
                        isMobile: isMobile,
                      ),
                      const SizedBox(width: 14),
                      _buildBusinessSubTab(
                        index: 1,
                        label: '✦ Customizable Plan & Add-Ons',
                        icon: LucideIcons.sliders,
                        isMobile: isMobile,
                      ),
                    ],
                  ),
                ),
        ),
        SizedBox(height: isMobile ? 18 : 24),

        if (_selectedBusinessSubTab == 0) ...[
          // ─── 4. UPGRADE WORKSPACE TIER SECTION TITLE ───
          Container(
            key: _upgradeTiersKey,
            child: _buildUpgradeSectionHeader(
              'Upgrade Workspace Tier',
              isMobile,
            ),
          ),
          const SizedBox(height: 18),

          // ─── 5. FIVE SUBSCRIPTION CARDS (SIDE-BY-SIDE WITH UPGRADE PLAN LOGIC) ───
          _buildTierCards(isMobile),
          SizedBox(height: isMobile ? 26 : 36),

          // ─── 6. PLAN FEATURES COMPARISON TABLE (94 FEATURES x 5 TIERS MATRIX) ───
          Container(
            key: _featuresComparisonKey,
            child: PlanFeaturesComparisonTable(
              isMobile: isMobile,
              activeTierNumber: _currentBusinessTier,
              onUpgrade: (newTier) {
                setState(() => _currentBusinessTier = newTier);
              },
            ),
          ),
          SizedBox(height: isMobile ? 26 : 36),

          // ─── 7. OPTIONAL CAPABILITY ADD-ONS ───
          _buildAddOnsSection(isMobile),
        ] else ...[
          // ─── 4. OPTIONAL CAPABILITY ADD-ONS ALONE (NO BOOSTERS OR EXTRA SECTIONS) ───
          _buildAddOnsSection(isMobile),
        ],
      ],
    );
  }

  Widget _buildBusinessSubTab({
    required int index,
    required String label,
    required IconData icon,
    bool isMobile = false,
  }) {
    final bool isSelected = _selectedBusinessSubTab == index;
    final Color activeColor = _darkForestGreen;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedBusinessSubTab = index;
        });
      },
      borderRadius: BorderRadius.circular(25),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: isMobile ? 42 : 48,
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 14 : 24,
          vertical: isMobile ? 6 : 0,
        ),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : Colors.white,
          borderRadius: BorderRadius.circular(25),
          border: isSelected
              ? null
              : Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: isMobile ? 14 : 16,
              color: isSelected ? Colors.white : const Color(0xFF1E293B),
            ),
            SizedBox(width: isMobile ? 6 : 9),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: isMobile ? 12.5 : 14,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTier3RequiredDialog(String moduleName) {
    final activeTierData = _tiers.firstWhere(
      (t) => t.tierNumber == _currentBusinessTier,
      orElse: () => _tiers.first,
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                LucideIcons.lock,
                size: 20,
                color: Color(0xFFD97706),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Tier 3 Required for Add-ons',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Customizable add-ons ($moduleName) are only applicable from Standard (Tier 3) and above.',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E293B),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Your workspace is currently on ${activeTierData.name} (Tier $_currentBusinessTier). Before Tier 3, customizable add-ons cannot be provisioned. Upgrade to Tier 3 (Standard) to enable multi-branch, extra users, cloud storage, and compliance add-on packs.',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: const Color(0xFF64748B),
                height: 1.45,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _currentBusinessTier = 3;
              });
              final messenger = ScaffoldMessenger.of(context);
              messenger.hideCurrentSnackBar();
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    'Successfully upgraded to Standard (Tier 3)! Customizable add-ons are now unlocked.',
                    style: GoogleFonts.inter(),
                  ),
                  backgroundColor: const Color(0xFF135029),
                  behavior: SnackBarBehavior.floating,
                  width: 460,
                ),
              );
            },
            icon: const Icon(
              LucideIcons.arrowUpRight,
              size: 16,
              color: Colors.white,
            ),
            label: Text(
              'Upgrade to Standard (Tier 3)',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF135029),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddOnDetailsDialog(Map<String, String> item) {
    final String moduleName = item['module']!;
    final bool isAdded = _activeAddOns.contains(moduleName);
    final spec =
        _addOnSpecs[moduleName] ??
        {
          'unit': 'unit',
          'unitPlural': 'units',
          'monthlyRate': 199,
          'annualRate': 2388,
          'defaultQty': 1,
          'minQty': 1,
          'maxQty': 50,
          'step': 1,
          'isQuantifiable': false,
        };
    final bool isQuantifiable = spec['isQuantifiable'] as bool? ?? false;
    final int minQty = spec['minQty'] as int? ?? 1;
    final int maxQty = spec['maxQty'] as int? ?? 50;
    final int step = spec['step'] as int? ?? 1;
    final String unit = spec['unit'] as String? ?? 'unit';
    final String unitPlural = spec['unitPlural'] as String? ?? 'units';
    final int monthlyRate = spec['monthlyRate'] as int? ?? 199;
    final int annualRate = spec['annualRate'] as int? ?? 2388;

    int selectedQty =
        _activeAddOnQuantities[moduleName] ?? (spec['defaultQty'] as int? ?? 1);
    bool isAnnual = _activeAddOnIsAnnual[moduleName] ?? false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final int unitPrice = isAnnual ? annualRate : monthlyRate;
          final int calculatedTotal = isQuantifiable
              ? (unitPrice * selectedQty)
              : unitPrice;
          final String billingPeriodText = isAnnual ? '/ yr' : '/ mo';

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    LucideIcons.plusCircle,
                    size: 20,
                    color: Color(0xFF16A34A),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isAdded ? 'Manage $moduleName' : 'Add $moduleName',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['includes']!,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: const Color(0xFF475569),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Billing Cycle Choice
                    Text(
                      'Choose Billing Frequency:',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setDialogState(() => isAnnual = false),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: !isAnnual
                                    ? const Color(0xFFDCFCE7)
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: !isAnnual
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFFE2E8F0),
                                  width: !isAnnual ? 1.5 : 1.0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        !isAnnual
                                            ? LucideIcons.checkCircle2
                                            : LucideIcons.circle,
                                        size: 14,
                                        color: !isAnnual
                                            ? const Color(0xFF16A34A)
                                            : const Color(0xFF94A3B8),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Monthly',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: !isAnnual
                                              ? const Color(0xFF15803D)
                                              : const Color(0xFF475569),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item['monthly']!,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            onTap: () => setDialogState(() => isAnnual = true),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: isAnnual
                                    ? const Color(0xFFEFF6FF)
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isAnnual
                                      ? const Color(0xFF2563EB)
                                      : const Color(0xFFE2E8F0),
                                  width: isAnnual ? 1.5 : 1.0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        isAnnual
                                            ? LucideIcons.checkCircle2
                                            : LucideIcons.circle,
                                        size: 14,
                                        color: isAnnual
                                            ? const Color(0xFF2563EB)
                                            : const Color(0xFF94A3B8),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Annual',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: isAnnual
                                              ? const Color(0xFF1E40AF)
                                              : const Color(0xFF475569),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item['annual']!,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF2563EB),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Quantity Stepper (for quantifiable items)
                    if (isQuantifiable) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Select Quantity:',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF334155),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: selectedQty > minQty
                                      ? () => setDialogState(
                                          () => selectedQty -= step,
                                        )
                                      : null,
                                  icon: const Icon(LucideIcons.minus, size: 14),
                                  padding: const EdgeInsets.all(6),
                                  constraints: const BoxConstraints(),
                                  splashRadius: 18,
                                  color: const Color(0xFF475569),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Text(
                                    '$selectedQty ${selectedQty == 1 ? unit : unitPlural}',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: selectedQty < maxQty
                                      ? () => setDialogState(
                                          () => selectedQty += step,
                                        )
                                      : null,
                                  icon: const Icon(LucideIcons.plus, size: 14),
                                  padding: const EdgeInsets.all(6),
                                  constraints: const BoxConstraints(),
                                  splashRadius: 18,
                                  color: const Color(0xFF475569),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Total Calculation Box
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Calculated Cost:',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                              Text(
                                '₹${_formatCurrency(calculatedTotal)} $billingPeriodText',
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF135029),
                                ),
                              ),
                            ],
                          ),
                          if (isQuantifiable && selectedQty > 1) ...[
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                '($selectedQty × ₹${_formatCurrency(unitPrice)} $billingPeriodText)',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: const Color(0xFF94A3B8),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.checkCircle2,
                          size: 14,
                          color: Color(0xFF16A34A),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Active on your workspace tier (Tier $_currentBusinessTier)',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF16A34A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Close',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ),
              if (isAdded)
                OutlinedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    setState(() {
                      _activeAddOns.remove(moduleName);
                      _activeAddOnQuantities.remove(moduleName);
                      _activeAddOnIsAnnual.remove(moduleName);
                    });
                    final messenger = ScaffoldMessenger.of(context);
                    messenger.hideCurrentSnackBar();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'Removed $moduleName add-on from workspace.',
                          style: GoogleFonts.inter(),
                        ),
                        backgroundColor: const Color(0xFF475569),
                        behavior: SnackBarBehavior.floating,
                        width: 380,
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Remove Add-On',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _activeAddOns.add(moduleName);
                    _activeAddOnQuantities[moduleName] = selectedQty;
                    _activeAddOnIsAnnual[moduleName] = isAnnual;
                  });
                  final messenger = ScaffoldMessenger.of(context);
                  messenger.hideCurrentSnackBar();
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        isAdded
                            ? 'Updated $moduleName to $selectedQty ${selectedQty == 1 ? unit : unitPlural}!'
                            : 'Successfully activated $moduleName ($selectedQty ${selectedQty == 1 ? unit : unitPlural}) for your workspace!',
                        style: GoogleFonts.inter(),
                      ),
                      backgroundColor: const Color(0xFF135029),
                      behavior: SnackBarBehavior.floating,
                      width: 440,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF135029),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  isAdded ? 'Update Add-on' : 'Confirm & Add to Plan',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // OPTIONAL CAPABILITY ADD-ONS SECTION (Matching Screenshot 4)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildAddOnsSection(bool isMobile) {
    final List<Map<String, String>> addOns = [
      {
        'module': 'Extra Sub IDs',
        'monthly': '₹199 / user / mo',
        'annual': '₹2,388 / user / yr',
        'includes':
            'Add more user logins with custom role permissions (Billing, Stock, Accountant)',
      },
      {
        'module': 'Extra Branches',
        'monthly': '₹399 / branch / mo',
        'annual': '₹4,788 / branch / yr',
        'includes':
            'Expand to additional showrooms with isolated stock & consolidated HQ reports',
      },
      {
        'module': 'Cloud Storage',
        'monthly': '₹149 / mo (50 GB)',
        'annual': '₹1,788 / yr',
        'includes':
            'Additional 50 GB secure cloud storage for receipts, invoices & documents',
      },
      {
        'module': 'E-Way Bill Packs',
        'monthly': '₹299 / pack (500 APIs)',
        'annual': '₹299 / pack (500 APIs)',
        'includes': 'On-demand credit packs for NIC live E-Way Bill generation',
      },
      {
        'module': 'Sales E-Invoice',
        'monthly': '₹299 / pack (500 APIs)',
        'annual': '₹299 / pack (500 APIs)',
        'includes':
            'On-demand credit packs for government IRP portal E-Invoicing (IRN & QR)',
      },
      {
        'module': 'Priority Support',
        'monthly': '₹799 / mo',
        'annual': '₹9,588 / yr',
        'includes':
            'Dedicated support queue with prioritized ticketing and fast response SLA',
      },
      {
        'module': 'Advanced Analytics',
        'monthly': '₹599 / mo',
        'annual': '₹7,188 / yr',
        'includes':
            'AI-powered cohort analytics, cashflow forecasts, and margin intelligence',
      },
      {
        'module': 'Custom Domain Portals',
        'monthly': '₹999 / mo',
        'annual': '₹11,988 / yr',
        'includes':
            'Run your customer billing and supplier portal on your own company domain',
      },
      {
        'module': 'Employees (HR Headcount)',
        'monthly': '₹60 / employee / mo',
        'annual': '₹720 / employee / yr',
        'includes':
            'Scale employee database and automated payroll processing capacity',
      },
    ];

    final bool isApplicable = _currentBusinessTier >= 3;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.plusCircle,
                      size: 20,
                      color: Color(0xFF16A34A),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Cliks Business — Optional Capability Add-ons',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                              letterSpacing: -0.3,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isApplicable
                                  ? const Color(0xFFDCFCE7)
                                  : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isApplicable
                                    ? const Color(0xFF86EFAC)
                                    : const Color(0xFFFDE68A),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isApplicable
                                      ? LucideIcons.checkCircle2
                                      : LucideIcons.lock,
                                  size: 12,
                                  color: isApplicable
                                      ? const Color(0xFF15803D)
                                      : const Color(0xFFB45309),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isApplicable
                                      ? 'Tier $_currentBusinessTier Active'
                                      : 'Tier 3+ Only',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isApplicable
                                        ? const Color(0xFF15803D)
                                        : const Color(0xFFB45309),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Scale seats, locations, or compliance calls on demand without having to force-upgrade your core subscription. Customizable add-ons are applicable starting from Standard (Tier 3) and above.',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      if (_activeAddOns.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.checkCheck,
                                size: 16,
                                color: Color(0xFF16A34A),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'Active Add-ons (${_activeAddOns.length}):',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF15803D),
                                      ),
                                    ),
                                    ..._activeAddOns.map((name) {
                                      final qty =
                                          _activeAddOnQuantities[name] ?? 1;
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFF86EFAC),
                                          ),
                                        ),
                                        child: Text(
                                          qty > 1 ? '$name (${qty}x)' : name,
                                          style: GoogleFonts.inter(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF166534),
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Table
          if (isMobile)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
              child: Column(
                children: addOns.map((item) {
                  final moduleName = item['module']!;
                  final isAdded = _activeAddOns.contains(moduleName);
                  final qty = _activeAddOnQuantities[moduleName] ?? 1;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isAdded
                          ? const Color(0xFFF0FDF4)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isAdded
                            ? const Color(0xFF86EFAC)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                moduleName,
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (!isApplicable)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _showTier3RequiredDialog(moduleName),
                                icon: const Icon(
                                  LucideIcons.lock,
                                  size: 12,
                                  color: Color(0xFF64748B),
                                ),
                                label: Text(
                                  'Tier 3+',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: Color(0xFFCBD5E1),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              )
                            else if (isAdded)
                              ElevatedButton.icon(
                                onPressed: () => _showAddOnDetailsDialog(item),
                                icon: const Icon(
                                  LucideIcons.check,
                                  size: 12,
                                  color: Colors.white,
                                ),
                                label: Text(
                                  qty > 1 ? 'Added (${qty}x)' : 'Added',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF16A34A),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              )
                            else
                              ElevatedButton.icon(
                                onPressed: () => _showAddOnDetailsDialog(item),
                                icon: const Icon(
                                  LucideIcons.plus,
                                  size: 12,
                                  color: Colors.white,
                                ),
                                label: Text(
                                  'Add',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _darkForestGreen,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Text(
                                'Monthly: ${item['monthly']!}',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Text(
                                'Annual: ${item['annual']!}',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF166534),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item['includes']!,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFF475569),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            )
          else
          LayoutBuilder(
            builder: (context, constraints) {
              const double minWidth = 1060;
              final bool shouldScroll = constraints.maxWidth < minWidth;

              final tableContent = SizedBox(
                width: shouldScroll ? minWidth : constraints.maxWidth,
                child: Column(
                  children: [
                    // Table Header Bar
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        border: Border(
                          top: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
                          bottom: BorderSide(
                            color: Color(0xFFE2E8F0),
                            width: 1.0,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                'Add-on Module',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                'Monthly Rate',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 16),
                              child: Text(
                                'Annual Rate',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 6,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 16),
                              child: Text(
                                'What it Includes',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                'Action',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Rows
                    ...addOns.asMap().entries.map((entry) {
                      final item = entry.value;
                      final isLast = entry.key == addOns.length - 1;
                      final bool isAdded = _activeAddOns.contains(
                        item['module'],
                      );

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: isLast
                              ? null
                              : const Border(
                                  bottom: BorderSide(
                                    color: Color(0xFFF1F5F9),
                                    width: 1.0,
                                  ),
                                ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Text(
                                  item['module']!,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Text(
                                  item['monthly']!,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 16),
                                child: Text(
                                  item['annual']!,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 6,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 16),
                                child: Text(
                                  item['includes']!,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF64748B),
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: !isApplicable
                                    ? OutlinedButton.icon(
                                        onPressed: () =>
                                            _showTier3RequiredDialog(
                                              item['module']!,
                                            ),
                                        icon: const Icon(
                                          LucideIcons.lock,
                                          size: 12,
                                          color: Color(0xFF64748B),
                                        ),
                                        label: Text(
                                          'Requires Tier 3+',
                                          style: GoogleFonts.inter(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF64748B),
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFFF8FAFC,
                                          ),
                                          side: const BorderSide(
                                            color: Color(0xFFCBD5E1),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 7,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                          ),
                                        ),
                                      )
                                    : isAdded
                                    ? ElevatedButton.icon(
                                        onPressed: () =>
                                            _showAddOnDetailsDialog(item),
                                        icon: const Icon(
                                          LucideIcons.check,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                        label: Text(
                                          (_activeAddOnQuantities[item['module']] ??
                                                      1) >
                                                  1
                                              ? 'Added (${_activeAddOnQuantities[item['module']]}x) ✓'
                                              : 'Added ✓',
                                          style: GoogleFonts.inter(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFF16A34A,
                                          ),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 7,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                          ),
                                          elevation: 0,
                                        ),
                                      )
                                    : ElevatedButton.icon(
                                        onPressed: () =>
                                            _showAddOnDetailsDialog(item),
                                        icon: const Icon(
                                          LucideIcons.plus,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                        label: Text(
                                          'Add to Plan',
                                          style: GoogleFonts.inter(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFF135029,
                                          ),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 7,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                          ),
                                          elevation: 0,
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
              );

              if (shouldScroll) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: tableContent,
                );
              }
              return tableContent;
            },
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // FIN-PRO SECTION (Completely matching Business section SaaS UI)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildFinProSection(bool isMobile) {
    final days = _remainingTime.inDays;
    final hours = _remainingTime.inHours % 24;
    final mins = _remainingTime.inMinutes % 60;

    final finProTiers = [
      _SubscriptionTierData(
        tierNumber: 1,
        topTag: 'SOLO PRACTITIONER',
        name: 'Fin-Pro Solo',
        headline:
            'Perfect for solo practitioners and independent chartered accountants.',
        originalMonthlyPrice: '₹1,199',
        offerMonthlyPrice: '₹799',
        fullAnnualPrice: '₹9,588',
        discountTag: 'Save ₹400',
        icon: LucideIcons.shieldCheck,
        billingCycleText: 'Billed annually at ₹9,588 / yr',
        billingSubtext: 'Price per practitioner, billed annually',
        extraWidget: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.user, size: 14, color: Color(0xFF64748B)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Solo Practitioner License',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF475569),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '1 Seat',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
        features: const [
          'Manage up to 25 Active Client Ledgers',
          'Standard Multi-Client GST/ITR Reporting',
          'Direct Auditing & Daybook Verification Logs',
          'Automated Exporting to CSV/Excel formats',
          'Priority Email & Live Chat Support',
          'Standard CA Digital Stamp & Verification',
        ],
      ),
      _SubscriptionTierData(
        tierNumber: 2,
        topTag: 'FIRM ENTERPRISE',
        name: 'Fin-Pro Firm',
        headline:
            'Designed for scaling accounting firms and collaborative auditing teams.',
        originalMonthlyPrice: '₹2,499',
        offerMonthlyPrice: '₹1,499',
        fullAnnualPrice: '₹17,988',
        discountTag: 'Save ₹1,000',
        icon: LucideIcons.crown,
        billingCycleText: 'Billed annually at ₹17,988 / yr',
        billingSubtext: 'Price per firm, billed annually',
        isTopTier: true,
        extraWidget: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Total Team Members:',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E293B),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  if (_finProTeamMembers > 1) {
                    setState(() => _finProTeamMembers--);
                  }
                },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.minus,
                      size: 12,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  '$_finProTeamMembers',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
              InkWell(
                onTap: () {
                  setState(() => _finProTeamMembers++);
                },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.plus,
                      size: 12,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        features: [
          'Manage Unlimited Active Client Ledgers',
          'Custom White-Labeled Client Report Generation',
          '$_finProTeamMembers Team Members included by default',
          'Additional members at just ₹299/month each',
          'Live Chat Support & Direct API Sandbox Access',
          'Automated Audit Trail & Role Permissions',
        ],
      ),
    ];

    final cards = finProTiers
        .map(
          (tier) => _buildSingleSubscriptionCard(
            tier: tier,
            activeTierNumber: _currentFinProTier,
            onUpgrade: (newTier) {
              setState(() => _currentFinProTier = newTier);
            },
            days: days,
            hours: hours,
            mins: mins,
          ),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildUpgradeSectionHeader('Upgrade Fin-Pro Practice Tier', isMobile),
        const SizedBox(height: 18),
        if (isMobile)
          Column(children: [cards[0], const SizedBox(height: 18), cards[1]])
        else
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 20),
                    Expanded(child: cards[1]),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // PARTNER LAUNCH DESK SECTION (Completely matching Business section SaaS UI)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildPartnerLaunchDeskSection(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sub-selector tabs: [ Investor Club ] [ Products & Ideas ]
        Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildPartnerSubTab(
                  index: 0,
                  label: 'Investor Club',
                  icon: LucideIcons.crown,
                  isMobile: isMobile,
                ),
                SizedBox(width: isMobile ? 8 : 14),
                _buildPartnerSubTab(
                  index: 1,
                  label: 'Products & Ideas',
                  icon: LucideIcons.zap,
                  isMobile: isMobile,
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: isMobile ? 18 : 24),

        if (_selectedPartnerTab == 0)
          _buildInvestorClubTab(isMobile)
        else
          _buildProductsAndIdeasTab(isMobile),
      ],
    );
  }

  Widget _buildPartnerSubTab({
    required int index,
    required String label,
    required IconData icon,
    bool isMobile = false,
  }) {
    final bool isSelected = _selectedPartnerTab == index;
    final Color activeColor = index == 1
        ? const Color(0xFFE11D48)
        : _darkForestGreen;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedPartnerTab = index;
        });
      },
      borderRadius: BorderRadius.circular(25),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: isMobile ? 42 : 48,
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 14 : 24,
          vertical: isMobile ? 6 : 0,
        ),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : Colors.white,
          borderRadius: BorderRadius.circular(25),
          border: isSelected
              ? null
              : Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: isMobile ? 14 : 16,
              color: isSelected ? Colors.white : const Color(0xFF1E293B),
            ),
            SizedBox(width: isMobile ? 6 : 9),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: isMobile ? 12.5 : 14,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvestorClubTab(bool isMobile) {
    final days = _remainingTime.inDays;
    final hours = _remainingTime.inHours % 24;
    final mins = _remainingTime.inMinutes % 60;

    final investorTiers = const [
      _SubscriptionTierData(
        tierNumber: 1,
        topTag: 'BASIC INVESTOR',
        name: 'Basic Investor',
        headline:
            'Access curated startup directories with a limit of 20 pitches.',
        originalMonthlyPrice: '₹1,499',
        offerMonthlyPrice: '₹999',
        fullAnnualPrice: '₹11,988',
        discountTag: 'Save ₹500',
        icon: LucideIcons.shieldCheck,
        billingCycleText: 'Billed annually at ₹11,988 / yr',
        billingSubtext: 'Price per investor desk, billed annually',
        features: [
          'Access up to 20 startup pitches',
          'Filter pitches by industry and funding goal',
          'Direct contact channels with verified founders',
          'Real-time notifications for newly listed ventures',
          'Standard Deal Room Document Viewer',
          'Weekly Curated Angel Syndicate Digest',
        ],
      ),
      _SubscriptionTierData(
        tierNumber: 2,
        topTag: 'PRO INVESTOR',
        name: 'Pro Investor',
        headline:
            'Expanded access for active investors with a limit of 50 pitches.',
        originalMonthlyPrice: '₹2,999',
        offerMonthlyPrice: '₹1,999',
        fullAnnualPrice: '₹23,988',
        discountTag: 'Save ₹1,000',
        icon: LucideIcons.crown,
        billingCycleText: 'Billed annually at ₹23,988 / yr',
        billingSubtext: 'Price per investor desk, billed annually',
        isTopTier: true,
        features: [
          'Access up to 50 startup pitches',
          'Direct contact details for startup listings',
          'Interactive deal rooms & shared pitch folders',
          '1-on-1 deal flow consultations with steering team',
          'VIP Access to Private Founder Demo Days',
          'Priority Direct Syndicate Co-Investment Rights',
        ],
      ),
    ];

    final cards = investorTiers
        .map(
          (tier) => _buildSingleSubscriptionCard(
            tier: tier,
            activeTierNumber: _currentInvestorTier,
            onUpgrade: (newTier) {
              setState(() => _currentInvestorTier = newTier);
            },
            days: days,
            hours: hours,
            mins: mins,
          ),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildUpgradeSectionHeader('Upgrade Investor Club Tier', isMobile),
        const SizedBox(height: 18),
        if (isMobile)
          Column(children: [cards[0], const SizedBox(height: 18), cards[1]])
        else
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 20),
                    Expanded(child: cards[1]),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // PRODUCTS & IDEAS TAB (Completely matching our SaaS cards UI)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildProductsAndIdeasTab(bool isMobile) {
    final days = _remainingTime.inDays;
    final hours = _remainingTime.inHours % 24;
    final mins = _remainingTime.inMinutes % 60;

    final productsTiers = const [
      _SubscriptionTierData(
        tierNumber: 1,
        topTag: 'FOUNDATIONAL INNOVATOR',
        name: 'Monthly Innovator',
        headline:
            'Monthly access for founders seeking foundational product testing.',
        originalMonthlyPrice: '₹699',
        offerMonthlyPrice: '₹499',
        fullAnnualPrice: '₹5,988',
        discountTag: 'Save ₹200',
        icon: LucideIcons.shieldCheck,
        billingCycleText: 'Billed monthly at ₹499 / mo',
        billingSubtext: 'Price per founder desk, billed monthly',
        isTopTier: false,
        features: [
          'Early access to new platform updates',
          'Standard community mastermind forum access',
          'List active roadmaps/pitches in the Deal Marketplace',
          'Standard investor-ready pitch templates',
        ],
      ),
      _SubscriptionTierData(
        tierNumber: 2,
        topTag: 'YEARLY SOVEREIGN',
        name: 'Yearly Founder',
        headline:
            'Annual sovereign tier with lifetime fee freeze and VIP gala entry.',
        originalMonthlyPrice: '₹5,988',
        offerMonthlyPrice: '₹4,999',
        fullAnnualPrice: '₹4,999',
        discountTag: 'Save ₹989',
        icon: LucideIcons.crown,
        billingCycleText: 'Billed annually at ₹4,999 / yr',
        billingSubtext: 'Equivalent to ₹417 per month • Lifetime Freeze',
        isTopTier: true,
        features: [
          'All features of Monthly Innovator tier',
          'Unlimited active roadmaps/pitches in the Marketplace',
          'Featured homepage and dashboard spotlight placement',
          'VIP reserved seat at the Annual Founder\'s Gala',
          'Lifetime subscription fee freeze guarantee',
        ],
      ),
    ];

    final cards = productsTiers
        .map(
          (tier) => _buildSingleSubscriptionCard(
            tier: tier,
            activeTierNumber: _currentProductsTier,
            onUpgrade: (newTier) {
              setState(() => _currentProductsTier = newTier);
            },
            days: days,
            hours: hours,
            mins: mins,
          ),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildUpgradeSectionHeader('Upgrade Workspace Tier', isMobile),
        const SizedBox(height: 18),
        if (isMobile)
          Column(children: [cards[0], const SizedBox(height: 18), cards[1]])
        else
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 20),
                    Expanded(child: cards[1]),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 4. BILLING & STATEMENT HISTORY (Matching uploaded Image 2 exactly)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildBillingHistorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title & History Icon OUTSIDE on top of container
        Row(
          children: [
            const Icon(LucideIcons.history, color: _darkForestGreen, size: 19),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'Billing & Statement History',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _darkForestGreen,
                  letterSpacing: -0.3,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // White card container with table
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.tableBorder),
            boxShadow: const [],
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double minWidth = 840;
              final bool shouldScroll = constraints.maxWidth < minWidth;

              final tableWidget = SizedBox(
                width: shouldScroll ? minWidth : constraints.maxWidth,
                child: Column(
                  children: [
                    // Table Header Bar (#F8FAFC)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        border: Border(
                          bottom: BorderSide(
                            color: Color(0xFFE5E7EB),
                            width: 1.0,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: _buildTableHeaderText('INVOICE ID'),
                          ),
                          Expanded(
                            flex: 3,
                            child: _buildTableHeaderText('BILLING DATE'),
                          ),
                          Expanded(
                            flex: 3,
                            child: _buildTableHeaderText('TIER DETAILS'),
                          ),
                          Expanded(
                            flex: 3,
                            child: _buildTableHeaderText('PAYMENT MODE'),
                          ),
                          Expanded(
                            flex: 2,
                            child: _buildTableHeaderText('STATUS'),
                          ),
                          Expanded(
                            flex: 2,
                            child: _buildTableHeaderText(
                              'AMOUNT PAID',
                              alignRight: true,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Table Row 1 (From Image 6)
                    _buildTableRow(
                      invoiceId: 'INV-2026-1137',
                      billingDate: '2026-11-11',
                      tierDetails: 'Elite Suite',
                      paymentMode: 'Cashfree PG',
                      status: 'Paid',
                      amountPaid: '₹29,988',
                      isLast: false,
                    ),

                    // Table Row 2
                    _buildTableRow(
                      invoiceId: 'INV-2025-0682',
                      billingDate: '2025-09-10',
                      tierDetails: 'Tier 3 (Growth)',
                      paymentMode: 'HDFC NetBanking',
                      status: 'Paid',
                      amountPaid: '₹7,188',
                      isLast: false,
                    ),

                    // Table Row 3
                    _buildTableRow(
                      invoiceId: 'INV-2024-0321',
                      billingDate: '2024-09-10',
                      tierDetails: 'Tier 2 (Standard)',
                      paymentMode: 'UPI AutoPay',
                      status: 'Paid',
                      amountPaid: '₹4,788',
                      isLast: true,
                    ),
                  ],
                ),
              );

              if (shouldScroll) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: tableWidget,
                );
              }
              return tableWidget;
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTableHeaderText(String label, {bool alignRight = false}) {
    return Align(
      alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: AppColors.darkText,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _buildTableRow({
    required String invoiceId,
    required String billingDate,
    required String tierDetails,
    required String paymentMode,
    required String status,
    required String amountPaid,
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1.0),
              ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              invoiceId,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              billingDate,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              tierDetails,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              paymentMode,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    status,
                    style: GoogleFonts.inter(
                      color: const Color(0xFF15803D),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                amountPaid,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

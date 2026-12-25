import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../widgets/bento/bento.dart';
import '../../../data/account_provider.dart';
import '../../billing/widgets/plan_features_comparison_table.dart';
import '../models/subscription_models.dart';
import '../providers/subscription_provider.dart';
import '../repositories/subscription_repository.dart';
import '../services/cashfree_payment_service.dart';

export '../providers/subscription_provider.dart';

class SubscriptionScreen extends ConsumerWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(currentSubscriptionScopeProvider);
    return _SubscriptionContent(
      key: ValueKey(scope),
      scope: scope,
      subscriptionState: ref.watch(activeSubscriptionProvider(scope)),
      repository: ref.watch(subscriptionRepositoryProvider(scope)),
      payments: ref.watch(subscriptionPaymentServiceProvider(scope)),
    );
  }
}

class _SubscriptionContent extends ConsumerStatefulWidget {
  const _SubscriptionContent({
    super.key,
    required this.scope,
    required this.subscriptionState,
    required this.repository,
    required this.payments,
  });

  final SubscriptionScope scope;
  final AsyncValue<ActiveSubscription?> subscriptionState;
  final SubscriptionRepository repository;
  final CashfreePaymentService payments;

  @override
  ConsumerState<_SubscriptionContent> createState() => _SubscriptionPageState();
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

class _SubscriptionPageState extends ConsumerState<_SubscriptionContent>
    with SingleTickerProviderStateMixin {
  // Dark Forest Green brand color palette matching other macOS sections (#135029)
  static const Color _darkForestGreen = Color(0xFF135029);
  static const Color _lightMintGreen = Color(0xFFEAFAE3);
  static const Color _mintBorder = Color(0xFFD1F2C2);

  // Section Navigation Tabs (BUSINESS, FIN-PRO, PARTNER LAUNCH DESK)
  int _selectedMainTab = 0; // 0: BUSINESS, 1: FIN-PRO, 2: PARTNER LAUNCH DESK
  int _selectedPartnerTab = 0; // 0: Investor Club, 1: Products & Ideas
  int _selectedBottomTab = 0; // 0: Feature Modules, 1: Billing History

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
  int get _currentBusinessTier {
    final tier = _subscription?.tier.toLowerCase();
    if (tier == null) return 0;
    final words = tier.split(RegExp(r'[^a-z]+'));
    return _tiers
            .where((item) => words.contains(item.name.toLowerCase()))
            .map((item) => item.tierNumber)
            .firstOrNull ??
        0;
  }

  final SubscriptionBillingCycle _billingCycle = SubscriptionBillingCycle.yearly;
  TrialConfig? _trialConfig;
  String? _trialConfigError;
  ActiveSubscription? get _subscription {
    final subscription = widget.subscriptionState.valueOrNull;
    return subscription?.isCurrent == true ? subscription : null;
  }

  ActiveSubscriptionNotifier get _activeSubscriptionNotifier =>
      ref.read(activeSubscriptionProvider(widget.scope).notifier);

  PendingSubscriptionPayment? _pendingPayment;
  final Set<String> _expandedTierFeatures = {};
  bool _busy = false;
  bool _loadingPendingPayment = true;
  DialogRoute<void>? _progressRoute;

  bool get _hasCurrentSubscription =>
      _subscription != null &&
      _subscription!.isCurrent &&
      !_subscription!.tier.toLowerCase().contains('free');

  String get _expiryLabel => _subscription?.expiresAt == null
      ? '—'
      : MaterialLocalizations.of(
          context,
        ).formatMediumDate(_subscription!.expiresAt!.toLocal());

  int _planAmount(_SubscriptionTierData tier, SubscriptionBillingCycle cycle) =>
      int.parse(
        (cycle == SubscriptionBillingCycle.monthly
                ? tier.offerMonthlyPrice
                : tier.fullAnnualPrice)
            .replaceAll(RegExp(r'[^0-9]'), ''),
      );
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

    unawaited(_loadTrialConfig());
    unawaited(_loadPendingPayment());
  }

  Future<void> _loadTrialConfig() async {
    try {
      final config = await widget.repository.getTrialConfig();
      if (mounted) {
        setState(() {
          _trialConfig = config;
          _trialConfigError = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _trialConfigError = 'Could not load trial availability.',
        );
      }
    }
  }

  Future<void> _loadPendingPayment() async {
    try {
      final pending = widget.repository.accountEmail.isEmpty
          ? null
          : await widget.payments.getPendingPayment();
      if (mounted) setState(() => _pendingPayment = pending);
    } catch (_) {
      // The payment service checks storage again before creating an order.
    } finally {
      if (mounted) setState(() => _loadingPendingPayment = false);
    }
  }

  void _showProgress(String message) {
    if (!mounted || _progressRoute != null) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    );
    _progressRoute = route;
    unawaited(navigator.push(route));
  }

  void _hideProgress() {
    final route = _progressRoute;
    _progressRoute = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  void _onPaymentStage(SubscriptionPaymentStage stage) {
    if (!mounted) return;
    switch (stage) {
      case SubscriptionPaymentStage.creatingOrder:
        _showProgress('Initializing payment...');
      case SubscriptionPaymentStage.checkout:
        _hideProgress();
      case SubscriptionPaymentStage.verifying:
        _showProgress('Verifying payment, please do not close...');
    }
  }

  Future<void> _runPayment(
    Future<VerifyPaymentResponse> Function() work, {
    Future<void> Function()? retry,
  }) async {
    if (_busy || _loadingPendingPayment) return;
    setState(() => _busy = true);
    final activeSubscription = _activeSubscriptionNotifier;
    ActiveSubscription? activated;
    Object? failure;
    try {
      final verified = await work();
      activated = ActiveSubscription(
        tier: verified.tier!,
        expiresAt: verified.expiresAt!,
      );
      activeSubscription.applyActivation(activated);
      unawaited(activeSubscription.refreshActivation(activated));
    } on CheckoutDeferred {
      // Keep the saved session available after the customer leaves checkout.
    } catch (error) {
      failure = error;
    } finally {
      _hideProgress();
      if (mounted) {
        await _loadPendingPayment();
        if (mounted) setState(() => _busy = false);
      }
    }
    if (!mounted) return;
    if (activated != null) {
      await _showActivation('Payment verified', activated);
    } else if (failure != null) {
      final pending = _pendingPayment;
      final missingOrder =
          failure is SubscriptionApiException && failure.statusCode == 404;
      await _showFailure(
        'Payment not confirmed',
        failure,
        retry: missingOrder
            ? null
            : pending == null
            ? retry
            : _canVerify(pending)
            ? _retryPendingPayment
            : null,
      );
    }
  }

  Future<void> _checkPendingPayment() => _runPayment(() {
    _showProgress('Verifying payment, please do not close...');
    return widget.payments.checkPendingPayment();
  });

  Future<void> _retryPendingPayment() {
    if (_pendingPayment?.hasSession != true) {
      return _checkPendingPayment();
    }
    return _runPayment(
      () => widget.payments.resumePendingPayment(
        onStage: _onPaymentStage,
        onCheckout: _openBrowserCheckout,
      ),
    );
  }

  Future<bool> _openBrowserCheckout(
    PendingSubscriptionPayment pending,
    Future<void> Function() openCheckout,
  ) async {
    if (!mounted) return false;
    var opening = false;
    var opened = false;
    String? error;
    final order = pending.checkoutSession;
    final amount = order?.orderAmount;
    final currency = order?.orderCurrency;
    return await showDialog<bool>(
          context: context,
          builder: (_) => StatefulBuilder(
            builder: (dialogContext, update) => AlertDialog(
              title: const Text('Cashfree checkout'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (amount != null && currency != null)
                    Text('Total due: $currency ${amount.toStringAsFixed(2)}'),
                  Text(
                    error ??
                        (opened
                            ? 'Finish checkout in your browser, then return here to check the payment.'
                            : 'Continue in your browser to pay for ${pending.planName}.'),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: opening
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Check later'),
                ),
                FilledButton(
                  onPressed: opening
                      ? null
                      : opened
                      ? () => Navigator.pop(dialogContext, true)
                      : () async {
                          update(() {
                            opening = true;
                            error = null;
                          });
                          try {
                            await openCheckout();
                            if (dialogContext.mounted) {
                              update(() => opened = true);
                            }
                          } on CheckoutException catch (failure) {
                            if (dialogContext.mounted) {
                              update(() => error = failure.message);
                            }
                          } finally {
                            if (dialogContext.mounted) {
                              update(() => opening = false);
                            }
                          }
                        },
                  child: Text(
                    opening
                        ? 'Opening…'
                        : opened
                        ? 'Check payment'
                        : 'Open Cashfree',
                  ),
                ),
              ],
            ),
          ),
        ) ??
        false;
  }

  Future<void> _startTrial() async {
    if (_busy ||
        _hasCurrentSubscription ||
        _pendingPayment != null ||
        _subscription?.trialUsed == true) {
      return;
    }
    setState(() => _busy = true);
    _showProgress('Activating your trial…');
    final activeSubscription = _activeSubscriptionNotifier;
    ActiveSubscription? activated;
    Object? failure;
    try {
      final trial = await widget.repository.startTrial();
      activated = ActiveSubscription(
        tier: trial.tier,
        expiresAt: trial.expiresAt,
      );
      activeSubscription.applyActivation(activated);
    } catch (error) {
      failure = error;
    } finally {
      _hideProgress();
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    if (activated != null) {
      await _showActivation('Trial started', activated);
    } else if (failure != null) {
      await _showFailure('Could not start trial', failure, retry: _startTrial);
    }
  }

  Future<void> _showActivation(
    String title,
    ActiveSubscription subscription,
  ) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(
        '${subscription.tier}\nExpires ${MaterialLocalizations.of(context).formatMediumDate(subscription.expiresAt!.toLocal())}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    ),
  );

  Future<void> _showFailure(
    String title,
    Object error, {
    Future<void> Function()? retry,
    String retryLabel = 'Retry',
  }) async {
    final shouldRetry = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(
          error is FormatException
              ? 'The subscription server returned an invalid response.'
              : error.toString(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Close'),
          ),
          if (retry != null)
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(retryLabel),
            ),
        ],
      ),
    );
    if (mounted && shouldRetry == true && retry != null) await retry();
  }

  @override
  void dispose() {
    if (_progressRoute != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _hideProgress());
    }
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
      name: 'Starter',
      headline:
          'Micro subscription for single-branch stores & small enterprises.',
      originalMonthlyPrice: '₹4,999',
      offerMonthlyPrice: '₹250',
      fullAnnualPrice: '₹3,000',
      discountTag: 'Save ₹1,999',
      icon: LucideIcons.store,
      features: [
        '1 Branch / Godown',
        '5,000 Sales Invoices & 2,500 Purchase Bills / year',
        '1,000 Active Stock SKUs',
        'Basic Customers & Suppliers',
        '1 GB Cloud Storage Tracker',
        'Full Billing & Purchases Dashboards',
        'Simple Billing & Basic Purchase Bills',
        'Financial Planner, 2 Groups, 5 Wallets & 15 Splits',
      ],
      isCurrentPlan: false,
      billingSubtext: '(Equivalent to ₹250 per month)',
    ),
    _SubscriptionTierData(
      tierNumber: 2,
      topTag: '',
      name: 'Micro',
      headline: 'Ideal for emerging single-branch retail & growing SMBs.',
      originalMonthlyPrice: '₹9,999',
      offerMonthlyPrice: '₹583',
      fullAnnualPrice: '₹6,996',
      discountTag: 'Save ₹3,003',
      icon: LucideIcons.shieldCheck,
      features: [
        '1 Bank Account & Basic Purchase Orders',
        '15,000 Sales Invoices & 7,500 Purchase Bills / year',
        'Categories, Bulk CSV & Stock Valuation',
        '5 Staff & Basic Payroll',
        'Purchase Returns, Sales Returns & Delivery Challans',
        'P&L, Receivables & Payables',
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
        '1 Sub-ID & 3 Bank Accounts',
        '30,000 Sales Invoices & 15,000 Purchase Bills / year',
        'Connected Suppliers & Customers',
        '10 Staff',
        '3,600 E-Invoices & 1,080 E-Way Bills / year',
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
        '3 Sub-IDs & 5 Bank Accounts',
        '50,000 Sales Invoices & 25,000 Purchase Bills / year',
        'Full Reports & Manual RECON',
        '25 Staff (Advanced HR & Payroll)',
        '7,200 E-Invoices & 1,800 E-Way Bills / year',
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
        '5 Sub-IDs & 10 Bank Accounts',
        '1,00,000 Sales Invoices & 50,000 Purchase Bills / year',
        'Full Activity Audit & Auto-RECON',
        '100 Staff (HR & Full Sync Payroll)',
        '10,800 E-Invoices & 3,600 E-Way Bills / year',
        '10 Godowns & Full White-Labeling',
        '50 GB Cloud Storage & Daily Auto-Backup',
        'POS 15 Counters + Customizable Kiosk Mode',
      ],
      isTopTier: true,
      billingSubtext: '(Equivalent to ₹2,499 per month)',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 950;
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
              // ─── TRIAL PERIOD BANNER (All Features Unlocked) ───
              if (widget.subscriptionState.hasError)
                ListTile(
                  title: const Text(
                    'Could not load your current subscription.',
                  ),
                  trailing: TextButton(
                    onPressed: _activeSubscriptionNotifier.reload,
                    child: const Text('Retry'),
                  ),
                ),
              _buildTrialPeriodBanner(),
              if (_pendingPayment != null) _buildPendingPaymentCard(),
              SizedBox(height: isMobile ? 18 : 24),

              // ─── BUSINESS SECTION (Standard Tiers + Key Quotas) ───
              _buildBusinessSection(isMobile),
              SizedBox(height: isMobile ? 20 : 28),

              // ─── BOTTOM TABS: FEATURE MODULES & BILLING HISTORY ───
              Container(
                key: _billingHistoryKey,
                child: _buildBottomTabsSection(isMobile),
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

    return titleSection;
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
          value: _expiryLabel,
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
      activePlanName =
          _subscription?.tier ??
          (widget.subscriptionState.isLoading
              ? 'Loading your subscription…'
              : 'No confirmed plan');
      activePlanDesc = _hasCurrentSubscription
          ? 'Your workspace subscription is active.'
          : 'Choose a plan to activate your workspace subscription.';
      activeRenewalAmount = '—';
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
                        _expiryLabel,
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
                      _expiryLabel,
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
            onUpgrade: (_) {},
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
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: List.generate(_tiers.length, (i) {
                final tier = _tiers[i];
                final isSelected = i == safeIdx;
                final isCurrent = tier.tierNumber == _currentBusinessTier;
                return Expanded(
                  child: InkWell(
                    key: ValueKey('subscription-tier-${tier.tierNumber}'),
                    onTap: () => setState(() => _selectedMobileTierIndex = i),
                    borderRadius: BorderRadius.circular(9),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? _darkForestGreen : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: _darkForestGreen.withValues(alpha: 0.2),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              tier.name,
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF475569),
                              ),
                            ),
                            if (isCurrent) ...[
                              const SizedBox(width: 4),
                              Container(
                                width: 5,
                                height: 5,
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
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),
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
              height: 26,
              alignment: Alignment.centerLeft,
              child: _buildTierTopBadge(tier, isCurrent),
            ),
            const SizedBox(height: 10),

            // ─── 2. TIER ICON & TOP-RIGHT DISCOUNT TAG ───
            SizedBox(
              height: 38,
              child: Row(
                children: [
                  _buildTierIcon(tier, accentColor, isCurrent),
                  const Spacer(),
                  if (!_tiers.contains(tier) ||
                      _billingCycle == SubscriptionBillingCycle.yearly)
                    _buildDiscountTag(tier, isCurrent),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // ─── 3. TIER NAME (Identical height for all cards) ───
            Container(
              height: 26,
              alignment: Alignment.centerLeft,
              child: Text(
                tier.name,
                style: GoogleFonts.inter(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: isGold
                      ? const Color(0xFF78350F)
                      : const Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 4),

            // ─── 4. TIER HEADLINE ───
            Text(
              tier.headline,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF64748B),
                height: 1.35,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Container(
              height: 30,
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

            // ─── 5. PRICING CONTAINER ───
            _buildPricingBox(tier, isCurrent),
            const SizedBox(height: 10),

            // ─── OPTIONAL EXTRA WIDGET (e.g. Stepper in Fin-Pro Firm) ───
            if (tier.extraWidget != null) ...[
              tier.extraWidget!,
              const SizedBox(height: 10),
            ],

            // ─── 6. ACTION CTA BUTTON ───
            _buildCtaButton(
              tier: tier,
              accentColor: accentColor,
              activeTierNumber: activeTierNumber,
              onUpgrade: onUpgrade,
            ),
            const SizedBox(height: 14),

            // ─── 7. WHAT'S INCLUDED HEADER ───
            Text(
              "WHAT'S INCLUDED",
              style: GoogleFonts.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: isGold
                    ? const Color(0xFF92400E)
                    : const Color(0xFF64748B),
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),

            // ─── 8. FEATURES LIST (Compact with Show more / Show less) ───
            ...( _expandedTierFeatures.contains(tier.name)
                    ? tier.features
                    : tier.features.take(3))
                .map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 7.0),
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
            if (tier.features.length > 3)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      if (_expandedTierFeatures.contains(tier.name)) {
                        _expandedTierFeatures.remove(tier.name);
                      } else {
                        _expandedTierFeatures.add(tier.name);
                      }
                    });
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: isGold
                        ? const Color(0xFFB45309)
                        : _darkForestGreen,
                  ),
                  icon: Icon(
                    _expandedTierFeatures.contains(tier.name)
                        ? LucideIcons.chevronUp
                        : LucideIcons.chevronDown,
                    size: 14,
                  ),
                  label: Text(
                    _expandedTierFeatures.contains(tier.name)
                        ? 'Show less'
                        : 'Show more (${tier.features.length - 3} more)',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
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
    if (_tiers.contains(tier)) {
      final cycleLabel = _billingCycle == SubscriptionBillingCycle.monthly
          ? 'month'
          : 'year';
      final price = _billingCycle == SubscriptionBillingCycle.monthly
          ? tier.offerMonthlyPrice
          : tier.fullAnnualPrice;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          '$price / $cycleLabel',
          style: GoogleFonts.inter(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: _darkForestGreen,
          ),
        ),
      );
    }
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
        key: ValueKey('subscribe-${tier.tierNumber}'),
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

  Future<void> _showPlanUpgradeDialog(
    _SubscriptionTierData tier,
    ValueChanged<int> onUpgrade,
  ) async {
    if (_busy || _loadingPendingPayment) return;
    if (!_tiers.contains(tier)) return;
    if (_pendingPayment != null) {
      await _showFailure(
        'Payment already started',
        'Resolve the earlier payment before starting a new subscription. Reference: ${_pendingPayment!.reference}.',
        retry: _canVerify(_pendingPayment!) ? _checkPendingPayment : null,
        retryLabel: 'Check status',
      );
      return;
    }
    final account = ref.read(activeAccountProvider);
    if (account.email.isEmpty) {
      await _showFailure(
        'Sign in required',
        'Sign in to purchase a subscription.',
      );
      return;
    }
    final cycle = _billingCycle;
    final isAnnual = cycle == SubscriptionBillingCycle.yearly;
    final baseAmount = _planAmount(tier, cycle).toDouble();
    final planName = tier.name == 'Elite' ? 'Elite Suite' : '${tier.name} Plan';

    final cartResult = await showDialog<double>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => _SubscriptionAddonsCartDialog(
        planName: planName,
        tierNumber: tier.tierNumber,
        planAmount: baseAmount,
        isAnnual: isAnnual,
        formatCurrency: (val) => _formatCurrency(val.round()),
      ),
    );
    if (!mounted || cartResult == null) return;

    final amount = cartResult.round();
    final formKey = GlobalKey<FormState>();
    var name = account.name.trim();
    var phone = account.phone?.trim() ?? '';
    final request = await showDialog<CreateOrderRequest>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Upgrade to $planName'),
        scrollable: true,
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total payable ₹${_formatCurrency(amount)} (incl. 18% GST) · ${cycle.name} billing',
              ),
              if (widget.repository.usesRecurringCheckout)
                const Text('Authorize recurring payments in Cashfree.')
              else
                const Text('One payment for this access period.'),
              const SizedBox(height: 8),
              Text(account.email),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: name,
                decoration: const InputDecoration(labelText: 'Customer name'),
                validator: (value) =>
                    value?.trim().isNotEmpty == true ? null : 'Enter a name.',
                onSaved: (value) => name = value!.trim(),
              ),
              TextFormField(
                initialValue: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone number'),
                validator: (value) =>
                    RegExp(
                      r'^\+?[0-9]{7,15}$',
                    ).hasMatch((value ?? '').replaceAll(RegExp(r'[\s()-]'), ''))
                    ? null
                    : 'Enter a valid phone number.',
                onSaved: (value) =>
                    phone = value!.replaceAll(RegExp(r'[\s()-]'), ''),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              formKey.currentState!.save();
              Navigator.of(context).pop(
                CreateOrderRequest(
                  amount: amount,
                  planName: planName,
                  billingCycle: cycle,
                  customerName: name,
                  customerEmail: account.email.trim(),
                  customerPhone: phone,
                ),
              );
            },
            child: const Text('Continue to Cashfree'),
          ),
        ],
      ),
    );
    if (!mounted || request == null) return;
    await _runPayment(
      () => widget.payments.startSubscriptionCheckout(
        request,
        onStage: _onPaymentStage,
        onCheckout: _openBrowserCheckout,
      ),
      retry: () => _showPlanUpgradeDialog(tier, onUpgrade),
    );
  }

  Widget _buildTrialPeriodBanner() {
    final config = _trialConfig;
    if (_trialConfigError != null) {
      return ListTile(
        title: Text(_trialConfigError!),
        trailing: TextButton(
          onPressed: _loadTrialConfig,
          child: const Text('Retry'),
        ),
      );
    }
    if (config == null ||
        !config.trialEnabled ||
        config.defaultTrialDays == 0 ||
        (_hasCurrentSubscription && _subscription?.isTrial != true)) {
      return const SizedBox.shrink();
    }

    final isTrialActive = _subscription?.isTrial == true;
    final remainingDays = isTrialActive && _subscription?.expiresAt != null
        ? _subscription!.expiresAt!
            .difference(DateTime.now())
            .inDays
            .clamp(0, config.defaultTrialDays)
        : config.defaultTrialDays;
    final isMobile = MediaQuery.sizeOf(context).width < 700;

    final badgeOrButton = isTrialActive
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFF0E683F),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Active Trial ($remainingDays Days Left)',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          )
        : (_subscription?.trialUsed != true
              ? FilledButton(
                  onPressed:
                      _busy || _loadingPendingPayment || _pendingPayment != null
                      ? null
                      : _startTrial,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0E683F),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Start ${config.defaultTrialDays}-Day Free Trial',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : const SizedBox.shrink());

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF135029), width: 1.3),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E683F),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        LucideIcons.sparkles,
                        color: Colors.white,
                        size: 20,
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
                              Text(
                                'Trial Period — All Features Unlocked',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD1FAE5),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${config.defaultTrialDays} DAYS DURATION',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF065F46),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '$remainingDays Trial Period day(s) remaining. Enjoy unlimited access to all Business modules before automatic transition to Free Plan.',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF334155),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                badgeOrButton,
              ],
            )
          : Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E683F),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    LucideIcons.sparkles,
                    color: Colors.white,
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
                            'Trial Period — All Features Unlocked',
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD1FAE5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${config.defaultTrialDays} DAYS DURATION',
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF065F46),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$remainingDays Trial Period day(s) remaining. Enjoy unlimited access to all Business modules before automatic transition to Free Plan.',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: const Color(0xFF334155),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                badgeOrButton,
              ],
            ),
    );
  }

  bool _canVerify(PendingSubscriptionPayment pending) =>
      widget.payments.canVerify(pending);

  Widget _buildPendingPaymentCard() {
    final pending = _pendingPayment!;
    final canVerify = _canVerify(pending);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Pending subscription payment for ${pending.planName}'),
            SelectableText('Reference: ${pending.reference}'),
            if (!canVerify)
              const Text(
                'Contact Cliks support with this reference before paying again.',
              ),
            OutlinedButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: pending.reference));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Payment reference copied.')),
                );
              },
              child: const Text('Copy reference'),
            ),
            if (canVerify)
              OutlinedButton(
                onPressed: _busy ? null : _checkPendingPayment,
                child: const Text('Check status'),
              ),
            if (canVerify && pending.hasSession)
              FilledButton(
                onPressed: _busy ? null : _retryPendingPayment,
                child: const Text('Resume checkout'),
              ),
          ],
        ),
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
        // ─── UPGRADE WORKSPACE TIER SECTION TITLE ───
        Container(
          key: _upgradeTiersKey,
          child: _buildUpgradeSectionHeader(
            'Upgrade Workspace Tier',
            isMobile,
          ),
        ),
        SizedBox(height: isMobile ? 12 : 16),

        // ─── FIVE SUBSCRIPTION CARDS ───
        _buildTierCards(isMobile),
        SizedBox(height: isMobile ? 20 : 28),

        // ─── PLAN FEATURES COMPARISON SUMMARY + MODAL ───
        Container(
          key: _featuresComparisonKey,
          child: PlanFeaturesComparisonTable(
            isMobile: isMobile,
            activeTierNumber: _currentBusinessTier,
            showModuleExplorer: false,
            onUpgrade: (newTier) => _showPlanUpgradeDialog(
              _tiers.firstWhere((tier) => tier.tierNumber == newTier),
              (_) {},
            ),
          ),
        ),
        SizedBox(height: isMobile ? 20 : 28),

        // ─── OPTIONAL CAPABILITY ADD-ONS (Desktop only; mobile uses Cart Modal) ───
        if (!isMobile) _buildAddOnsSection(isMobile),
      ],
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
              _showPlanUpgradeDialog(
                _tiers.firstWhere((tier) => tier.tierNumber == 3),
                (_) {},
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
                            top: BorderSide(
                              color: Color(0xFFE2E8F0),
                              width: 1.0,
                            ),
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
                                              borderRadius:
                                                  BorderRadius.circular(7),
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
                                              borderRadius:
                                                  BorderRadius.circular(7),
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
                                              borderRadius:
                                                  BorderRadius.circular(7),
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
  // 4. BOTTOM TABS: FEATURE MODULES & BILLING HISTORY
  // ═══════════════════════════════════════════════════════════════
  Widget _buildBottomTabsSection(bool isMobile) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.all(isMobile ? 10 : 14),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildBottomTabButton(
                      index: 0,
                      icon: LucideIcons.layers,
                      label: 'Feature Modules (9)',
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _buildBottomTabButton(
                      index: 1,
                      icon: LucideIcons.history,
                      label: 'Billing History',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          if (_selectedBottomTab == 0)
            PlanFeaturesComparisonTable.buildModuleExplorerContent(
              context: context,
              isMobile: isMobile,
              activeTierNumber: _currentBusinessTier,
              onUpgrade: (newTier) => _showPlanUpgradeDialog(
                _tiers.firstWhere((tier) => tier.tierNumber == newTier),
                (_) {},
              ),
            )
          else
            _buildBillingHistoryContent(isMobile),
        ],
      ),
    );
  }

  Widget _buildBottomTabButton({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _selectedBottomTab == index;
    return InkWell(
      onTap: () => setState(() => _selectedBottomTab = index),
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? _darkForestGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: _darkForestGreen.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : const Color(0xFF475569),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : const Color(0xFF475569),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillingHistoryContent(bool isMobile) {
    if (isMobile) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                LucideIcons.receipt,
                size: 20,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No billing history yet',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Your subscription invoices and payment receipts will appear here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const double minWidth = 840;
        final bool shouldScroll = constraints.maxWidth < minWidth;

        final tableWidget = SizedBox(
          width: shouldScroll ? minWidth : constraints.maxWidth,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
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
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No billing history is available here.'),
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
}

class _SubscriptionAddonsCartDialog extends StatefulWidget {
  final String planName;
  final int tierNumber;
  final double planAmount;
  final bool isAnnual;
  final String Function(double) formatCurrency;

  const _SubscriptionAddonsCartDialog({
    required this.planName,
    required this.tierNumber,
    required this.planAmount,
    required this.isAnnual,
    required this.formatCurrency,
  });

  @override
  State<_SubscriptionAddonsCartDialog> createState() =>
      _SubscriptionAddonsCartDialogState();
}

class _SubscriptionAddonsCartDialogState
    extends State<_SubscriptionAddonsCartDialog> {
  final Map<String, int> _quantities = {};
  int _cloudStoragePackIdx = 0; // 0: 10 GB, 1: 25 GB, 2: 50 GB

  static const _cloudPacks = [
    (label: '10 GB', monthly: 149.0, annual: 1788.0),
    (label: '25 GB', monthly: 349.0, annual: 4188.0),
    (label: '50 GB', monthly: 599.0, annual: 7188.0),
  ];

  List<({String name, String unit, double rate, int minTier, bool isCloud})>
      get _catalog {
    final a = widget.isAnnual;
    final cloud = _cloudPacks[_cloudStoragePackIdx];
    return [
      (
        name: 'Extra Sub IDs',
        unit: a ? 'user / yr' : 'user / mo',
        rate: a ? 1428.0 : 119.0,
        minTier: 2,
        isCloud: false,
      ),
      (
        name: 'Extra Branches',
        unit: a ? 'branch / yr' : 'branch / mo',
        rate: a ? 7200.0 : 600.0,
        minTier: 4,
        isCloud: false,
      ),
      (
        name: 'Cloud Storage',
        unit: a ? 'pack / yr' : 'pack / mo',
        rate: a ? cloud.annual : cloud.monthly,
        minTier: 1,
        isCloud: true,
      ),
      (
        name: 'E-Way Bill Packs',
        unit: a ? 'pack / yr' : 'pack / mo',
        rate: 299.0,
        minTier: 3,
        isCloud: false,
      ),
      (
        name: 'Priority Support',
        unit: a ? 'plan / yr' : 'plan / mo',
        rate: a ? 9588.0 : 799.0,
        minTier: 3,
        isCloud: false,
      ),
      (
        name: 'Sales E-Invoice Packs',
        unit: a ? 'pack / yr' : 'pack / mo',
        rate: 299.0,
        minTier: 3,
        isCloud: false,
      ),
      (
        name: 'Employees',
        unit: a ? 'employee / yr' : 'employee / mo',
        rate: a ? 720.0 : 60.0,
        minTier: 2,
        isCloud: false,
      ),
    ];
  }

  double get _addonsSubtotal {
    var sum = 0.0;
    for (final item in _catalog) {
      final qty = _quantities[item.name] ?? 0;
      if (qty > 0) sum += item.rate * qty;
    }
    return sum;
  }

  String _formatDecimalAmount(double value) {
    final rounded = (value * 100).round() / 100;
    final whole = rounded.truncate();
    final cents = ((rounded - whole) * 100).round();
    final wholeStr = widget.formatCurrency(whole.toDouble());
    if (cents == 0) return wholeStr;
    return '$wholeStr.${cents.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final eligible = _catalog
        .where((c) => widget.tierNumber >= c.minTier)
        .toList();
    final subtotal = widget.planAmount + _addonsSubtotal;
    final totalWithGst = subtotal * 1.18;
    final isMobile = MediaQuery.sizeOf(context).width < 600;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: 20,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Green Header
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              color: const Color(0xFF065F46),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      LucideIcons.shoppingCart,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Subscription & Add-ons Cart',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Customize your plan with optional capability add-ons before checkout',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFFD1FAE5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.x,
                        color: Colors.white,
                        size: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Selected Plan Box
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'SELECTED PLAN',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF15803D),
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.planName,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${widget.isAnnual ? 'Annual' : 'Monthly'} Billing • Excl. of 18% GST',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '₹${widget.formatCurrency(widget.planAmount)}',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Text(
                      'OPTIONAL ADD-ONS (${widget.isAnnual ? 'ANNUAL' : 'MONTHLY'})',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF475569),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 10),

                    ...eligible.map((item) {
                      final qty = _quantities[item.name] ?? 0;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: qty > 0
                                ? const Color(0xFF86EFAC)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '₹${widget.formatCurrency(item.rate)} / ${item.unit}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  if (item.isCloud) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      height: 32,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: const Color(0xFFCBD5E1),
                                        ),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<int>(
                                          value: _cloudStoragePackIdx,
                                          isDense: true,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF0F172A),
                                          ),
                                          items: List.generate(
                                            _cloudPacks.length,
                                            (idx) {
                                              final p = _cloudPacks[idx];
                                              final price = widget.isAnnual
                                                  ? p.annual
                                                  : p.monthly;
                                              final suffix =
                                                  widget.isAnnual ? 'yr' : 'mo';
                                              return DropdownMenuItem<int>(
                                                value: idx,
                                                child: Text(
                                                  '${p.label} — ₹${widget.formatCurrency(price)}/$suffix',
                                                ),
                                              );
                                            },
                                          ),
                                          onChanged: (val) {
                                            if (val != null) {
                                              setState(
                                                () => _cloudStoragePackIdx = val,
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (qty == 0)
                              OutlinedButton.icon(
                                onPressed: () => setState(
                                  () => _quantities[item.name] = 1,
                                ),
                                icon: const Icon(LucideIcons.plus, size: 13),
                                label: const Text(
                                  'Add',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF15803D),
                                  side: const BorderSide(
                                    color: Color(0xFFBBF7D0),
                                  ),
                                  backgroundColor: const Color(0xFFF0FDF4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              )
                            else
                              Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFF86EFAC),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      constraints: const BoxConstraints(
                                        minWidth: 28,
                                        minHeight: 28,
                                      ),
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(
                                        LucideIcons.minus,
                                        size: 13,
                                        color: Color(0xFF15803D),
                                      ),
                                      onPressed: () => setState(() {
                                        if (qty <= 1) {
                                          _quantities.remove(item.name);
                                        } else {
                                          _quantities[item.name] = qty - 1;
                                        }
                                      }),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      child: Text(
                                        '$qty',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF15803D),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      constraints: const BoxConstraints(
                                        minWidth: 28,
                                        minHeight: 28,
                                      ),
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(
                                        LucideIcons.plus,
                                        size: 13,
                                        color: Color(0xFF15803D),
                                      ),
                                      onPressed: () => setState(
                                        () => _quantities[item.name] = qty + 1,
                                      ),
                                    ),
                                  ],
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

            // Footer
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Row(
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF334155),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          Navigator.of(context).pop(totalWithGst),
                      icon: const Icon(LucideIcons.arrowRight, size: 15),
                      iconAlignment: IconAlignment.end,
                      label: Text(
                        'Proceed to Pay ₹${_formatDecimalAmount(totalWithGst)}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

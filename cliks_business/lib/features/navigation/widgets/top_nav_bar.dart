import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/navigation/navigation_provider.dart';
import '../../../core/widgets/avatar_widget.dart';
import '../../../widgets/modals/finance_modals.dart';
import '../../billing/audit_center/providers/ca_state_provider.dart';
import '../../billing/providers/expenses_provider.dart';
import '../../billing/providers/mobile_pos_header_provider.dart';
import '../providers/bit_tool_provider.dart';
import 'macos_right_utility_rail.dart';
import 'macos_account_menu_card.dart';
import 'macos_showroom_menu_card.dart';
import '../../subscription/models/route_access.dart';
import '../../subscription/models/subscription_limits.dart';
import '../../subscription/providers/subscription_provider.dart';
import '../../subscription/widgets/subscription_access_ui.dart';
import '../../../data/account_provider.dart';

class TopNavBar extends ConsumerStatefulWidget {
  const TopNavBar({super.key});

  @override
  ConsumerState<TopNavBar> createState() => _TopNavBarState();
}

class _TopNavBarState extends ConsumerState<TopNavBar> {
  bool _isSearchExpanded = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(caStateProvider.notifier).fetchIcaiVerification();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final navigation = ref.watch(navigationProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 950;
    final platform = Theme.of(context).platform;
    final isMacOS =
        (defaultTargetPlatform == TargetPlatform.macOS ||
        platform == TargetPlatform.macOS);
    final isWindows =
        (defaultTargetPlatform == TargetPlatform.windows ||
        platform == TargetPlatform.windows);
    final isLinux =
        (defaultTargetPlatform == TargetPlatform.linux ||
        platform == TargetPlatform.linux);
    final isDesktopPlatform =
        isMacOS || isWindows || isLinux || isDesktop || kIsWeb;
    final isProfileModule = navigation.currentModule == AppModule.profile;
    final headerColor = (!isDesktop && isProfileModule)
        ? AppColors.primaryGreen
        : AppColors.headerBackground;

    if (isDesktopPlatform) {
      return _buildMacOSNavBar(context, ref, isDesktop, navigation);
    }

    if (_isSearchExpanded && !isDesktop) {
      return Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(color: headerColor),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(
                LucideIcons.arrowLeft,
                color: Colors.white,
                size: 24,
              ),
              onPressed: () => setState(() => _isSearchExpanded = false),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white24),
                ),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  cursorColor: Colors.white,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(
                      LucideIcons.search,
                      color: Colors.white70,
                      size: 16,
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(
                        LucideIcons.x,
                        color: Colors.white70,
                        size: 16,
                      ),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _isSearchExpanded = false);
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    hintText: 'Search transactions, bills...',
                    hintStyle: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      );
    }

    return Container(
      height: 64,
      padding: EdgeInsets.only(
        left: isDesktop ? 16 : 8,
        right: isDesktop ? 0 : 4,
      ),
      decoration: BoxDecoration(color: headerColor),
      child: Row(
        children: [
          // Logo and Menu section
          Expanded(
            child: Row(
              children: [
                if (!isDesktop && navigation.currentModule != AppModule.profile)
                  Builder(
                    builder: (ctx) => IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      icon: const Icon(
                        LucideIcons.menu,
                        color: Colors.white,
                        size: 22,
                      ),
                      onPressed: () => Scaffold.of(ctx).openDrawer(),
                    ),
                  ),
                if (!isDesktop) const SizedBox(width: 2),
                Flexible(
                  child: InkWell(
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .setModuleAndRoute(AppModule.books, AppRoute.dashboard),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (![
                          AppRoute.people,
                          AppRoute.wallet,
                          AppRoute.transaction,
                          AppRoute.segregation,
                          AppRoute.splitCollect,
                          AppRoute.planner,
                          AppRoute.accounting,
                          AppRoute.expenses,
                          AppRoute.gst,
                          AppRoute.billing,
                          AppRoute.simpleBilling,
                          AppRoute.sales,
                          AppRoute.newSalesOrder,
                          AppRoute.customers,
                          AppRoute.returns,
                          AppRoute.purchase,
                          AppRoute.suppliers,
                          AppRoute.products,
                          AppRoute.stock,
                          AppRoute.warehouse,
                          AppRoute.inventory,
                          AppRoute.pos,
                          AppRoute.reports,
                          AppRoute.marketing,
                          AppRoute.barcodeGen,
                          AppRoute.auditHub,
                          AppRoute.fintech,
                          AppRoute.falc,
                          AppRoute.payroll,
                          AppRoute.allocateEmployeeLoan,
                          AppRoute.processMonthlyPayroll,
                          AppRoute.disburseSalaryAdvance,
                          AppRoute.attendance,
                          AppRoute.manualPunchEntry,
                          AppRoute.regularizeMissedPunch,
                          AppRoute.staff,
                          AppRoute.hr,
                        ].contains(navigation.currentRoute)) ...[
                          Container(
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE3FBEE),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Transform.scale(
                              scale: 1.04,
                              child: Image.asset(
                                'assets/images/icon.png',
                                width: 24,
                                height: 24,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (!isDesktop &&
                            navigation.currentRoute == AppRoute.pos &&
                            (() {
                              final limits = ref
                                  .watch(currentSubscriptionLimitsProvider)
                                  .valueOrNull;
                              return limits == null ||
                                  canAccessRoute(limits, AppRoute.pos);
                            })())
                          Flexible(
                            child: InkWell(
                              onTap: () {
                                final posHeader = ref.read(
                                  mobilePosHeaderProvider,
                                );
                                posHeader.onOpenWarehousePicker?.call();
                              },
                              borderRadius: BorderRadius.circular(6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Point of Sale (POS)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            ref
                                                .watch(mobilePosHeaderProvider)
                                                .selectedWarehouse,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        const Icon(
                                          LucideIcons.chevronDown,
                                          size: 10,
                                          color: Colors.white,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Flexible(
                            child: Text(
                              () {
                                switch (navigation.currentRoute) {
                                  case AppRoute.people:
                                    return 'People';
                                  case AppRoute.wallet:
                                    return 'Wallet';
                                  case AppRoute.transaction:
                                    return 'Transaction';
                                  case AppRoute.segregation:
                                    return 'Segregation';
                                  case AppRoute.splitCollect:
                                    return 'Split and Collect';
                                  case AppRoute.planner:
                                    return 'Planner';
                                  case AppRoute.accounting:
                                    return 'Accounting';
                                  case AppRoute.expenses:
                                    return 'Expenses';
                                  case AppRoute.gst:
                                    return 'GST Compliance';
                                  case AppRoute.billing:
                                    return 'Sales Invoice';
                                  case AppRoute.simpleBilling:
                                    return 'Simple Billing';
                                  case AppRoute.sales:
                                  case AppRoute.newSalesOrder:
                                    return 'Sales Invoice';
                                  case AppRoute.customers:
                                    return 'Customers';
                                  case AppRoute.returns:
                                    return 'Returns';
                                  case AppRoute.purchase:
                                    return 'Purchase Invoice';
                                  case AppRoute.suppliers:
                                    return 'Suppliers';
                                  case AppRoute.products:
                                    return 'Products';
                                  case AppRoute.stock:
                                    return 'Stock & Inventory';
                                  case AppRoute.warehouse:
                                    return 'Warehouse';
                                  case AppRoute.showrooms:
                                    return 'Showrooms & Multi-Branch';
                                  case AppRoute.subIds:
                                    return 'Manage Sub-IDs';
                                  case AppRoute.inventory:
                                    return 'Categories';
                                  case AppRoute.pos:
                                    return 'Point of Sale (POS)';
                                  case AppRoute.reports:
                                    return 'Reports & Analytics';
                                  case AppRoute.marketing:
                                    return 'Marketing Hub';
                                  case AppRoute.barcodeGen:
                                    return 'Barcode Generator';
                                  case AppRoute.auditHub:
                                    return 'Audit Hub';
                                  case AppRoute.fintech:
                                    return 'Audit Center';
                                  case AppRoute.falc:
                                    return 'Falc';
                                  case AppRoute.payroll:
                                  case AppRoute.allocateEmployeeLoan:
                                  case AppRoute.processMonthlyPayroll:
                                  case AppRoute.disburseSalaryAdvance:
                                    return 'Payroll';
                                  case AppRoute.attendance:
                                  case AppRoute.manualPunchEntry:
                                  case AppRoute.regularizeMissedPunch:
                                    return 'Attendance';
                                  case AppRoute.staff:
                                    return 'Staff';
                                  case AppRoute.hr:
                                    return 'Human Resources';
                                  case AppRoute.betaClub:
                                    return 'Partner Launch Desk';
                                  case AppRoute.storage:
                                    return 'Storage';
                                  default:
                                    return 'Cliks Business';
                                }
                              }(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isDesktop ? 20 : 16.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.5,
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

          if (isDesktop) ...[
            const Spacer(),
            // Central Animated Section (Search or Module Selector)
            Expanded(
              flex: _isSearchExpanded ? 8 : 0,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.1, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: _isSearchExpanded
                    ? Container(
                        key: const ValueKey('expanded_search'),
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                'Search analytics, people or documents...',
                            hintStyle: TextStyle(
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                            prefixIcon: const Icon(
                              LucideIcons.search,
                              color: Colors.white70,
                              size: 18,
                            ),
                            suffixIcon: IconButton(
                              icon: const Icon(
                                LucideIcons.x,
                                color: Colors.white70,
                                size: 18,
                              ),
                              onPressed: () =>
                                  setState(() => _isSearchExpanded = false),
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                          ),
                        ),
                      )
                    : Container(
                        key: const ValueKey('module_selector'),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ModulePill(
                              label: 'Books',
                              isActive:
                                  navigation.currentModule == AppModule.books,
                              onTap: () => ref
                                  .read(navigationProvider.notifier)
                                  .setModuleAndRoute(
                                    AppModule.books,
                                    AppRoute.dashboard,
                                  ),
                            ),
                            _ModulePill(
                              label: 'Payments',
                              isActive:
                                  navigation.currentModule ==
                                  AppModule.payments,
                              onTap: () => ref
                                  .read(navigationProvider.notifier)
                                  .setModuleAndRoute(
                                    AppModule.payments,
                                    AppRoute.people,
                                  ),
                            ),
                            _ModulePill(
                              label: 'Social',
                              isActive:
                                  navigation.currentModule == AppModule.social,
                              onTap: () => ref
                                  .read(navigationProvider.notifier)
                                  .setModuleAndRoute(
                                    AppModule.social,
                                    AppRoute.betaClub,
                                  ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            const Spacer(),
          ] else ...[
            const SizedBox(width: 4),
          ],

          // Right-side Action Buttons
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_isSearchExpanded) ...[
                // FIN PRO capsule tab - hidden on mobile
                if (ref.watch(finProTopButtonVisibleProvider) &&
                    navigation.currentRoute == AppRoute.dashboard) ...[
                  Visibility(
                    visible: false,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          ref
                              .read(navigationProvider.notifier)
                              .setRoute(AppRoute.auditHub);
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                              width: 0.8,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.landmark,
                                color: Colors.white,
                                size: 12,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'FIN PRO',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                ],
                if (isDesktop) const _PointsChip(),
                if (isDesktop) const SizedBox(width: 8),
                if (!isDesktop &&
                    navigation.currentRoute == AppRoute.pos &&
                    (() {
                      final limits = ref
                          .watch(currentSubscriptionLimitsProvider)
                          .valueOrNull;
                      return limits == null ||
                          canAccessRoute(limits, AppRoute.pos);
                    })())
                  _buildPosMobileHeaderActions(ref)
                else if (!isProfileModule)
                  IconButton(
                    visualDensity: isDesktop
                        ? VisualDensity.standard
                        : VisualDensity.compact,
                    padding: EdgeInsets.all(isDesktop ? 8 : 4),
                    constraints: isDesktop
                        ? const BoxConstraints()
                        : const BoxConstraints(minWidth: 34, minHeight: 34),
                    icon: Icon(
                      LucideIcons.search,
                      color: Colors.white,
                      size: isDesktop ? 22 : 20,
                    ),
                    onPressed: () => _openSectionSearchDialog(context),
                    tooltip: 'Search',
                  ),
              ],
              const SizedBox(width: 2),
              // Notification Button (Hidden on specific Finance/Sales/Inventory pages)
              if (![
                AppRoute.people,
                AppRoute.wallet,
                AppRoute.transaction,
                AppRoute.segregation,
                AppRoute.splitCollect,
                AppRoute.planner,
                AppRoute.accounting,
                AppRoute.expenses,
                AppRoute.gst,
                AppRoute.billing,
                AppRoute.simpleBilling,
                AppRoute.sales,
                AppRoute.newSalesOrder,
                AppRoute.customers,
                AppRoute.returns,
                AppRoute.purchase,
                AppRoute.suppliers,
                AppRoute.products,
                AppRoute.stock,
                AppRoute.warehouse,
                AppRoute.inventory,
                AppRoute.pos,
                AppRoute.reports,
                AppRoute.marketing,
                AppRoute.barcodeGen,
                AppRoute.auditHub,
                AppRoute.payroll,
                AppRoute.allocateEmployeeLoan,
                AppRoute.processMonthlyPayroll,
                AppRoute.disburseSalaryAdvance,
                AppRoute.attendance,
                AppRoute.manualPunchEntry,
                AppRoute.regularizeMissedPunch,
                AppRoute.staff,
                AppRoute.hr,
              ].contains(navigation.currentRoute))
                _buildNotificationsPopupMenu(
                  context,
                  ref,
                  iconSize: 18.0,
                  buttonSize: 34.0,
                ),
              const SizedBox(width: 4),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMacOSNavBar(
    BuildContext context,
    WidgetRef ref,
    bool isDesktop,
    NavigationState navigation,
  ) {
    final activeAccount = ref.watch(activeAccountProvider);
    final userEmail = activeAccount.email.trim().isNotEmpty
        ? activeAccount.email.trim()
        : '';
    final userDisplayName = userEmail.contains('@')
        ? userEmail.split('@').first
        : (activeAccount.name.isNotEmpty ? activeAccount.name : 'User');

    final screenWidth = MediaQuery.of(context).size.width;
    final isFullDesktop = screenWidth >= 1100;
    final isMediumDesktop = screenWidth >= 850 && screenWidth < 1100;
    final isCompact = screenWidth < 850;
    final isTiny = screenWidth < 680;

    final double actionSpacing = (screenWidth < 1250) ? 5.0 : 7.0;
    final double maxShowroomWidth = isFullDesktop
        ? ((screenWidth < 1250) ? 145.0 : 180.0)
        : (isMediumDesktop ? 130.0 : (isTiny ? 95.0 : 115.0));

    // In-place expanded search bar for compact/minimized desktop window
    if (_isSearchExpanded && !isFullDesktop) {
      return Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: const BoxDecoration(color: AppColors.headerBackground),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(
                LucideIcons.arrowLeft,
                color: Colors.white,
                size: 22,
              ),
              onPressed: () => setState(() => _isSearchExpanded = false),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white24),
                ),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  cursorColor: Colors.white,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(
                      LucideIcons.search,
                      color: Colors.white70,
                      size: 16,
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(
                        LucideIcons.x,
                        color: Colors.white70,
                        size: 16,
                      ),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _isSearchExpanded = false);
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    hintText: 'Search transactions, bills, analytics...',
                    hintStyle: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 64,
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 10 : 16),
      decoration: const BoxDecoration(color: AppColors.headerBackground),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Left and Right content row
          Row(
            children: [
              // Left: Logo + Brand Name (strictly 'Cliks Business', no section titles)
              InkWell(
                onTap: () => ref
                    .read(navigationProvider.notifier)
                    .setModuleAndRoute(AppModule.books, AppRoute.dashboard),
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3FBEE),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Transform.scale(
                        scale: 1.04,
                        child: Image.asset(
                          'assets/images/icon.png',
                          width: 28,
                          height: 28,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isTiny ? 'Cliks' : 'Cliks Business',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isCompact ? 17 : 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Right: Action items matching reference image
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. Search button
                  _buildMacOSCircleButton(
                    icon: LucideIcons.search,
                    tooltip: 'Search',
                    size: (screenWidth < 1250) ? 32.0 : 36.0,
                    iconSize: (screenWidth < 1250) ? 15.0 : 18.0,
                    onTap: () => _openSectionSearchDialog(context),
                  ),
                  SizedBox(width: actionSpacing),

                  // 2. Notifications Bell button connected live to API
                  _buildNotificationsPopupMenu(
                    context,
                    ref,
                    iconSize: (screenWidth < 1250) ? 15.0 : 18.0,
                    buttonSize: (screenWidth < 1250) ? 32.0 : 36.0,
                  ),
                  SizedBox(width: actionSpacing),

                  // 3. FIN PRO Capsule button (visible on top right in macOS header, controlled by finProTopButtonVisibleProvider)
                  if (ref.watch(finProTopButtonVisibleProvider)) ...[
                    if (screenWidth >= 800)
                      _buildMacOSCapsuleButton(
                        horizontalPadding: (screenWidth < 1250) ? 8.0 : 12.0,
                        height: (screenWidth < 1250) ? 32.0 : 36.0,
                        onTap: () {
                          ref
                              .read(navigationProvider.notifier)
                              .setModuleAndRoute(
                                AppModule.books,
                                AppRoute.auditHub,
                              );
                        },
                        tooltip: 'FIN-PRO Audit Hub',
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.landmark,
                              color: Colors.white,
                              size: 15,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'FIN-PRO',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      _buildMacOSCircleButton(
                        icon: LucideIcons.landmark,
                        tooltip: 'FIN-PRO Audit Hub',
                        size: (screenWidth < 1250) ? 32.0 : 36.0,
                        iconSize: (screenWidth < 1250) ? 15.0 : 18.0,
                        onTap: () {
                          ref
                              .read(navigationProvider.notifier)
                              .setModuleAndRoute(
                                AppModule.books,
                                AppRoute.auditHub,
                              );
                        },
                      ),
                    SizedBox(width: actionSpacing),
                  ],

                  // 4. User Profile Capsule button (ravinew2004 ▾ / ▴)
                  _buildMacOSCapsuleButton(
                    horizontalPadding: (screenWidth < 1250) ? 8.0 : 12.0,
                    height: (screenWidth < 1250) ? 32.0 : 36.0,
                    tooltip: 'Account Settings',
                    onTap: () {
                      ref
                              .read(macosShowroomMenuVisibleProvider.notifier)
                              .state =
                          false;
                      ref
                          .read(macosAccountMenuVisibleProvider.notifier)
                          .update((v) => !v);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.28),
                              width: 1,
                            ),
                          ),
                          child: AvatarWidget(
                            name: userDisplayName,
                            avatarUrl: activeAccount.avatarUrl,
                            size: 22,
                            fontSize: 11,
                          ),
                        ),
                        if (!isTiny) ...[
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: isFullDesktop
                                  ? ((screenWidth < 1250) ? 65.0 : 95.0)
                                  : (isMediumDesktop ? 60.0 : 50.0),
                            ),
                            child: Text(
                              userDisplayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isCompact ? 11.5 : 12.0,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 4),
                        Icon(
                          ref.watch(macosAccountMenuVisibleProvider)
                              ? LucideIcons.chevronUp
                              : LucideIcons.chevronDown,
                          color: Colors.white70,
                          size: 13,
                        ),
                      ],
                    ),
                  ),

                  // 5. Bit Tool Utility Rail Button (Squircle matching Image 1 & Image 2)
                  if (isFullDesktop) ...[
                    SizedBox(width: actionSpacing),
                    _buildMacOSSquircleButton(
                      tooltip: ref.watch(macosBetaAppsVisibleProvider)
                          ? 'Close Toolbar'
                          : 'Open Toolbar',
                      isActive: ref.watch(macosBetaAppsVisibleProvider),
                      size: (screenWidth < 1250) ? 32.0 : 36.0,
                      onTap: () {
                        ref
                                .read(macosAccountMenuVisibleProvider.notifier)
                                .state =
                            false;
                        ref
                                .read(macosShowroomMenuVisibleProvider.notifier)
                                .state =
                            false;
                        ref
                            .read(macosBetaAppsVisibleProvider.notifier)
                            .update((v) => !v);
                      },
                      child: BitToolIconWidget(
                        size: (screenWidth < 1250) ? 16.0 : 18.0,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),

          // Center: Module Selector (strictly centered and bounded between showroom and action icons)
          if (isFullDesktop)
            Positioned.fill(
              left: (screenWidth < 1250) ? 275.0 : 310.0,
              right: ref.watch(finProTopButtonVisibleProvider)
                  ? ((screenWidth < 1250) ? 335.0 : 385.0)
                  : ((screenWidth < 1250) ? 250.0 : 295.0),
              child: Align(
                alignment: Alignment.center,
                child: _isSearchExpanded
                    ? Container(
                        constraints: const BoxConstraints(maxWidth: 380),
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                          ),
                          cursorColor: Colors.white,
                          decoration: InputDecoration(
                            hintText: 'Search analytics, people, documents...',
                            hintStyle: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 13,
                            ),
                            prefixIcon: const Icon(
                              LucideIcons.search,
                              color: Colors.white70,
                              size: 18,
                            ),
                            suffixIcon: IconButton(
                              icon: const Icon(
                                LucideIcons.x,
                                color: Colors.white70,
                                size: 18,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _isSearchExpanded = false);
                              },
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                          ),
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildMacOSModulePill(
                                label: 'Books',
                                isActive:
                                    navigation.currentModule == AppModule.books,
                                onTap: () => ref
                                    .read(navigationProvider.notifier)
                                    .setModuleAndRoute(
                                      AppModule.books,
                                      AppRoute.dashboard,
                                    ),
                              ),
                              _buildMacOSModulePill(
                                label: 'Payments',
                                isActive:
                                    navigation.currentModule ==
                                    AppModule.payments,
                                onTap: () => ref
                                    .read(navigationProvider.notifier)
                                    .setModuleAndRoute(
                                      AppModule.payments,
                                      AppRoute.people,
                                    ),
                              ),
                              _buildMacOSModulePill(
                                label: 'Social',
                                isActive:
                                    navigation.currentModule ==
                                    AppModule.social,
                                onTap: () => ref
                                    .read(navigationProvider.notifier)
                                    .setModuleAndRoute(
                                      AppModule.social,
                                      AppRoute.betaClub,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMacOSCircleButton({
    required IconData icon,
    String? tooltip,
    VoidCallback? onTap,
    bool isActive = false,
    double size = 32,
    double iconSize = 16,
  }) {
    final button = Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive
                ? Colors.white
                : Colors.white.withValues(alpha: 0.12),
            border: Border.all(
              color: isActive
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.18),
              width: 1,
            ),
          ),
          child: Icon(
            icon,
            color: isActive ? const Color(0xFF166534) : Colors.white,
            size: iconSize,
          ),
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip, child: button);
    }
    return button;
  }

  Widget _buildMacOSSquircleButton({
    required Widget child,
    String? tooltip,
    VoidCallback? onTap,
    bool isActive = false,
    double size = 36,
  }) {
    final button = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isActive
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.white.withValues(alpha: 0.14),
            border: Border.all(
              color: isActive
                  ? const Color(0xFF86EFAC)
                  : Colors.white.withValues(alpha: 0.35),
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip, child: button);
    }
    return button;
  }

  Widget _buildMacOSCapsuleButton({
    required Widget child,
    String? tooltip,
    VoidCallback? onTap,
    double horizontalPadding = 9.0,
    double height = 32.0,
  }) {
    final button = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: Colors.white.withValues(alpha: 0.12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip, child: button);
    }
    return button;
  }

  Widget _buildMacOSModulePill({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(25),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF0F4622) : Colors.transparent,
          borderRadius: BorderRadius.circular(25),
          border: isActive
              ? Border.all(
                  color: Colors.white.withValues(alpha: 0.25),
                  width: 1.2,
                )
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.white70,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            fontSize: 12.0,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  Widget _buildExpenseHeaderActionButton(BuildContext context, WidgetRef ref) {
    final activeTab = ref.watch(expenseActiveTabProvider);
    String label = 'Record';
    IconData icon = LucideIcons.plus;
    VoidCallback onTap = () =>
        _openExpenseModal(context, const RecordExpenseModal());

    switch (activeTab) {
      case 1:
        label = 'Add Subs';
        icon = LucideIcons.plus;
        onTap = () =>
            _openExpenseModal(context, const AddRecurringSubscriptionModal());
        break;
      case 2:
        label = 'Set Budget';
        icon = LucideIcons.sliders;
        onTap = () => _openExpenseModal(context, const SetTeamBudgetModal());
        break;
      case 3:
        label = 'Lodge Claim';
        icon = LucideIcons.filePlus;
        onTap = () => _openExpenseModal(context, const LodgeStaffClaimModal());
        break;
      default:
        label = 'Record';
        icon = LucideIcons.plus;
        onTap = () => _openExpenseModal(context, const RecordExpenseModal());
        break;
    }

    return Container(
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 11, color: const Color(0xFF15803D)),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF15803D),
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openExpenseModal(BuildContext context, Widget modal) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => modal,
    );
  }

  Widget _buildNotificationsPopupMenu(
    BuildContext context,
    WidgetRef ref, {
    required double iconSize,
    double buttonSize = 36,
  }) {
    final notifState = ref.watch(bitToolNotificationsProvider);
    final notifNotifier = ref.read(bitToolNotificationsProvider.notifier);
    final notifications = notifState.notifications;
    final unreadCount = notifState.unreadCount;
    final displayBadgeCount = unreadCount;

    return PopupMenuButton<String>(
      offset: const Offset(0, 46),
      elevation: 12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      onOpened: () {
        notifNotifier.loadNotifications();
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: _buildNotificationHeader(
            context: context,
            unreadCount: displayBadgeCount,
            onMarkAllRead: () {
              notifNotifier.markAllAsRead();
              Navigator.of(context).maybePop();
            },
          ),
        ),
        if (notifications.isEmpty)
          PopupMenuItem<String>(
            enabled: false,
            child: Container(
              width: 340,
              padding: const EdgeInsets.symmetric(vertical: 24),
              alignment: Alignment.center,
              child: Text(
                notifState.isLoading
                    ? 'Loading notifications...'
                    : 'No notifications available',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ),
          )
        else ...[
          ...notifications.take(3).map((notif) {
            return PopupMenuItem<String>(
              value: notif.id,
              onTap: () {
                notifNotifier.markAsRead(notif.id);
              },
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: _buildNotificationCardItem(notif: notif),
            );
          }),
          if (notifications.length > 3)
            PopupMenuItem<String>(
              value: '__show_more__',
              onTap: () {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!context.mounted) return;
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.white,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(18),
                      ),
                    ),
                    builder: (sheetCtx) => DraggableScrollableSheet(
                      initialChildSize: 0.65,
                      minChildSize: 0.4,
                      maxChildSize: 0.9,
                      expand: false,
                      builder: (_, scrollController) => Column(
                        children: [
                          _buildNotificationHeader(
                            context: sheetCtx,
                            unreadCount: displayBadgeCount,
                            onMarkAllRead: () {
                              notifNotifier.markAllAsRead();
                              Navigator.of(sheetCtx).pop();
                            },
                          ),
                          const Divider(height: 1),
                          Expanded(
                            child: ListView.separated(
                              controller: scrollController,
                              padding: const EdgeInsets.all(12),
                              itemCount: notifications.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, idx) {
                                final notif = notifications[idx];
                                return InkWell(
                                  onTap: () =>
                                      notifNotifier.markAsRead(notif.id),
                                  borderRadius: BorderRadius.circular(10),
                                  child: _buildNotificationCardItem(
                                    notif: notif,
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                });
              },
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Container(
                width: 340,
                padding: const EdgeInsets.symmetric(vertical: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Text(
                  'Show more (${notifications.length - 3})',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF166534),
                  ),
                ),
              ),
            ),
        ],
      ],
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _buildMacOSCircleButton(
            icon: LucideIcons.bell,
            tooltip: 'Notifications',
            size: buttonSize,
            iconSize: iconSize,
          ),
          if (displayBadgeCount > 0)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                decoration: const BoxDecoration(
                  color: Color(0xFFEF4444),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '$displayBadgeCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    height: 1.0,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNotificationHeader({
    required BuildContext context,
    required int unreadCount,
    required VoidCallback onMarkAllRead,
  }) {
    return Container(
      width: 350,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6), width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Text(
                'Notifications',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: const Color(0xFF111827),
                ),
              ),
              if (unreadCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF166534),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$unreadCount',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
          InkWell(
            onTap: onMarkAllRead,
            child: Text(
              'Mark all read',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF166534),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCardItem({required NotificationModel notif}) {
    final bool isUnread = !notif.isRead;
    final String timeStr = _formatNotifTimeString(notif.createdAt);

    return Container(
      width: 340,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isUnread ? const Color(0xFFF0FDF4) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isUnread ? const Color(0xFFDCFCE7) : const Color(0xFFF3F4F6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            notif.message.isNotEmpty ? notif.message : notif.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500,
              fontSize: 12.5,
              color: const Color(0xFF111827),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            timeStr,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  String _formatNotifTimeString(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    String relative;
    if (diff.inSeconds < 60) {
      relative = 'Just now';
    } else if (diff.inMinutes < 60) {
      relative = '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      relative = '${diff.inHours}h ago';
    } else {
      relative = '${diff.inDays}d ago';
    }

    final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'pm' : 'am';
    final timeStr = '${hour.toString().padLeft(2, '0')}:$minute $period';

    return '$relative · $timeStr';
  }

  Widget _buildPosMobileHeaderActions(WidgetRef ref) {
    final posHeader = ref.watch(mobilePosHeaderProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Settings Button
        InkWell(
          onTap: () => posHeader.onOpenSettings?.call(),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.settings, size: 13, color: Colors.white),
                SizedBox(width: 4),
                Text(
                  'Settings',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 5),

        // 2. 3-Dot Icon with the 4 POS Actions
        PopupMenuButton<String>(
          tooltip: 'POS Menu',
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          color: Colors.white,
          elevation: 8,
          position: PopupMenuPosition.under,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  LucideIcons.ellipsisVertical,
                  size: 16,
                  color: Colors.white,
                ),
                if (posHeader.heldCartsCount > 0)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF59E0B),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          onSelected: (val) {
            switch (val) {
              case 'warehouse':
                posHeader.onOpenWarehousePicker?.call();
                break;
              case 'hold_carts':
                posHeader.onOpenHeldCarts?.call();
                break;
              case 'history':
                posHeader.onOpenHistory?.call();
                break;
              case 'quick_add':
                posHeader.onQuickAddProduct?.call();
                break;
            }
          },
          itemBuilder: (ctx) => [
            // 1. Select POS Warehouse
            const PopupMenuItem<String>(
              value: 'warehouse',
              height: 40,
              child: Row(
                children: [
                  Icon(
                    LucideIcons.warehouse,
                    size: 15,
                    color: Color(0xFF166534),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Select POS Warehouse',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                ],
              ),
            ),
            // 2. Hold Carts
            PopupMenuItem<String>(
              value: 'hold_carts',
              height: 40,
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.pauseCircle,
                    size: 15,
                    color: Color(0xFFEA580C),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Hold Carts',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                  ),
                  if (posHeader.heldCartsCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEA580C),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${posHeader.heldCartsCount}',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // 3. Sales History
            const PopupMenuItem<String>(
              value: 'history',
              height: 40,
              child: Row(
                children: [
                  Icon(LucideIcons.history, size: 15, color: Color(0xFF2563EB)),
                  SizedBox(width: 10),
                  Text(
                    'Sales History',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                ],
              ),
            ),
            // 4. Quick Add Product
            const PopupMenuItem<String>(
              value: 'quick_add',
              height: 40,
              child: Row(
                children: [
                  Icon(
                    LucideIcons.plusCircle,
                    size: 15,
                    color: Color(0xFF166534),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Quick Add Product',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _openSectionSearchDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (dialogContext) => _GlobalSectionSearchDialog(
        onSelectSection: (section, allowed, minimum) {
          Navigator.of(dialogContext).pop();
          if (!allowed) {
            final minLabel = minimum?.label ?? 'higher plan';
            showSubscriptionLimit(
              context,
              SubscriptionLimitException(
                'Upgrade to $minLabel to access ${section.title}.',
              ),
            );
            return;
          }
          ref
              .read(navigationProvider.notifier)
              .setModuleAndRoute(section.module, section.route);
        },
      ),
    );
  }
}

class _SearchableSectionItem {
  final String title;
  final String group;
  final AppModule module;
  final AppRoute route;
  final IconData icon;
  final String keywords;

  const _SearchableSectionItem({
    required this.title,
    required this.group,
    required this.module,
    required this.route,
    required this.icon,
    this.keywords = '',
  });
}

class _GlobalSectionSearchDialog extends ConsumerStatefulWidget {
  final void Function(
    _SearchableSectionItem section,
    bool allowed,
    BusinessTier? minimum,
  ) onSelectSection;

  const _GlobalSectionSearchDialog({required this.onSelectSection});

  @override
  ConsumerState<_GlobalSectionSearchDialog> createState() =>
      _GlobalSectionSearchDialogState();
}

class _GlobalSectionSearchDialogState
    extends ConsumerState<_GlobalSectionSearchDialog> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';

  static const List<_SearchableSectionItem> _sections = [
    _SearchableSectionItem(
      title: 'Dashboard',
      group: 'Books',
      module: AppModule.books,
      route: AppRoute.dashboard,
      icon: LucideIcons.layoutGrid,
      keywords: 'overview home summary kpi',
    ),
    _SearchableSectionItem(
      title: 'Accounting',
      group: 'Books • Finance',
      module: AppModule.books,
      route: AppRoute.accounting,
      icon: LucideIcons.calculator,
      keywords: 'ledger balance sheet pnl p&l day book',
    ),
    _SearchableSectionItem(
      title: 'Expenses',
      group: 'Books • Finance',
      module: AppModule.books,
      route: AppRoute.expenses,
      icon: LucideIcons.receipt,
      keywords: 'itc budgets subscriptions reimbursements',
    ),
    _SearchableSectionItem(
      title: 'Tax & GST',
      group: 'Books • Finance',
      module: AppModule.books,
      route: AppRoute.gst,
      icon: LucideIcons.percent,
      keywords: 'gstr gst filing tax compliance',
    ),
    _SearchableSectionItem(
      title: 'Audit Center',
      group: 'Books • Finance',
      module: AppModule.books,
      route: AppRoute.auditHub,
      icon: LucideIcons.shieldCheck,
      keywords: 'ca audit finpro verification',
    ),
    _SearchableSectionItem(
      title: 'Sales & Billing',
      group: 'Books • Sales',
      module: AppModule.books,
      route: AppRoute.sales,
      icon: LucideIcons.trendingUp,
      keywords: 'invoices orders returns delivery challan',
    ),
    _SearchableSectionItem(
      title: 'Simple Billing',
      group: 'Books • Sales',
      module: AppModule.books,
      route: AppRoute.simpleBilling,
      icon: LucideIcons.fileText,
      keywords: 'quick bill invoice',
    ),
    _SearchableSectionItem(
      title: 'Generate Invoice',
      group: 'Books • Sales',
      module: AppModule.books,
      route: AppRoute.newInvoice,
      icon: LucideIcons.plusCircle,
      keywords: 'new invoice create bill',
    ),
    _SearchableSectionItem(
      title: 'Customers & Udhaar',
      group: 'Books • Sales',
      module: AppModule.books,
      route: AppRoute.customers,
      icon: LucideIcons.users,
      keywords: 'crm clients receivables ledger',
    ),
    _SearchableSectionItem(
      title: 'Purchases & Bills',
      group: 'Books • Purchases',
      module: AppModule.books,
      route: AppRoute.purchase,
      icon: LucideIcons.shoppingCart,
      keywords: 'vendor purchase order po',
    ),
    _SearchableSectionItem(
      title: 'Suppliers',
      group: 'Books • Purchases',
      module: AppModule.books,
      route: AppRoute.suppliers,
      icon: LucideIcons.truck,
      keywords: 'vendors payables',
    ),
    _SearchableSectionItem(
      title: 'Products & Catalog',
      group: 'Books • Inventory',
      module: AppModule.books,
      route: AppRoute.products,
      icon: LucideIcons.package,
      keywords: 'sku items inventory catalog',
    ),
    _SearchableSectionItem(
      title: 'Categories',
      group: 'Books • Inventory',
      module: AppModule.books,
      route: AppRoute.inventory,
      icon: LucideIcons.folderTree,
      keywords: 'subcategories product groups',
    ),
    _SearchableSectionItem(
      title: 'Stock & Valuation',
      group: 'Books • Inventory',
      module: AppModule.books,
      route: AppRoute.stock,
      icon: LucideIcons.layers,
      keywords: 'batches expiry fifo transfers',
    ),
    _SearchableSectionItem(
      title: 'Warehouses & Godowns',
      group: 'Books • Inventory',
      module: AppModule.books,
      route: AppRoute.warehouse,
      icon: LucideIcons.warehouse,
      keywords: 'storage inward godown',
    ),
    _SearchableSectionItem(
      title: 'Showrooms',
      group: 'Books • Inventory',
      module: AppModule.books,
      route: AppRoute.showrooms,
      icon: LucideIcons.store,
      keywords: 'branches outlets multi branch',
    ),
    _SearchableSectionItem(
      title: 'Staff Directory',
      group: 'Books • HR',
      module: AppModule.books,
      route: AppRoute.staff,
      icon: LucideIcons.userCheck,
      keywords: 'employees hr leaves appraisals',
    ),
    _SearchableSectionItem(
      title: 'Attendance',
      group: 'Books • HR',
      module: AppModule.books,
      route: AppRoute.attendance,
      icon: LucideIcons.clock,
      keywords: 'punch shifts gps',
    ),
    _SearchableSectionItem(
      title: 'Payroll',
      group: 'Books • HR',
      module: AppModule.books,
      route: AppRoute.payroll,
      icon: LucideIcons.banknote,
      keywords: 'salary payslip pf esi loans advances',
    ),
    _SearchableSectionItem(
      title: 'POS Billing',
      group: 'Books',
      module: AppModule.books,
      route: AppRoute.pos,
      icon: LucideIcons.monitor,
      keywords: 'point of sale counter',
    ),
    _SearchableSectionItem(
      title: 'Reports',
      group: 'Books',
      module: AppModule.books,
      route: AppRoute.reports,
      icon: LucideIcons.barChart2,
      keywords: 'analytics statements',
    ),
    _SearchableSectionItem(
      title: 'Barcode Gen',
      group: 'Books',
      module: AppModule.books,
      route: AppRoute.barcodeGen,
      icon: LucideIcons.scanBarcode,
      keywords: 'labels qr print',
    ),
    _SearchableSectionItem(
      title: 'Marketing',
      group: 'Books',
      module: AppModule.books,
      route: AppRoute.marketing,
      icon: LucideIcons.megaphone,
      keywords: 'campaigns email templates roi',
    ),
    _SearchableSectionItem(
      title: 'People',
      group: 'Payments',
      module: AppModule.payments,
      route: AppRoute.people,
      icon: LucideIcons.users,
      keywords: 'contacts payees',
    ),
    _SearchableSectionItem(
      title: 'Transactions',
      group: 'Payments',
      module: AppModule.payments,
      route: AppRoute.transaction,
      icon: LucideIcons.history,
      keywords: 'payments history bank',
    ),
    _SearchableSectionItem(
      title: 'Segregation',
      group: 'Payments',
      module: AppModule.payments,
      route: AppRoute.segregation,
      icon: LucideIcons.split,
      keywords: 'groups buckets',
    ),
    _SearchableSectionItem(
      title: 'Split & Collect',
      group: 'Payments',
      module: AppModule.payments,
      route: AppRoute.splitCollect,
      icon: LucideIcons.activity,
      keywords: 'split bill collect',
    ),
    _SearchableSectionItem(
      title: 'Planner',
      group: 'Payments',
      module: AppModule.payments,
      route: AppRoute.planner,
      icon: LucideIcons.calendarDays,
      keywords: 'schedule reminders',
    ),
    _SearchableSectionItem(
      title: 'Subscription & Billing',
      group: 'Account',
      module: AppModule.books,
      route: AppRoute.subscription,
      icon: LucideIcons.creditCard,
      keywords: 'plan upgrade trial pricing',
    ),
    _SearchableSectionItem(
      title: 'Settings',
      group: 'Account',
      module: AppModule.books,
      route: AppRoute.settings,
      icon: LucideIcons.settings,
      keywords: 'preferences configuration',
    ),
    _SearchableSectionItem(
      title: 'Help & Support',
      group: 'Account',
      module: AppModule.books,
      route: AppRoute.help,
      icon: LucideIcons.helpCircle,
      keywords: 'support ticket faq',
    ),
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final limits = ref.watch(currentSubscriptionLimitsProvider).valueOrNull;
    final q = _query.trim().toLowerCase();
    final matches = _sections.where((s) {
      if (q.isEmpty) return true;
      return s.title.toLowerCase().contains(q) ||
          s.group.toLowerCase().contains(q) ||
          s.keywords.toLowerCase().contains(q);
    }).toList();

    final isMobile = MediaQuery.sizeOf(context).width < 600;

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 24,
        vertical: 28,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.search,
                    size: 18,
                    color: Color(0xFF166534),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      autofocus: true,
                      onChanged: (v) => setState(() => _query = v),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0F172A),
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Search sections (e.g. HR, Reports, Stock)...',
                        hintStyle: TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF94A3B8),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    color: const Color(0xFF64748B),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            Flexible(
              child: matches.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'No matching sections found.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: matches.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      itemBuilder: (_, index) {
                        final item = matches[index];
                        final minimum = minimumTierForRoute(item.route);
                        final allowed = limits == null
                            ? true
                            : canAccessRoute(limits, item.route);

                        return ListTile(
                          dense: true,
                          onTap: () =>
                              widget.onSelectSection(item, allowed, minimum),
                          leading: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: allowed
                                  ? const Color(0xFFECFDF5)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              item.icon,
                              size: 16,
                              color: allowed
                                  ? const Color(0xFF166534)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                          title: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: allowed
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFF64748B),
                            ),
                          ),
                          subtitle: Text(
                            item.group,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          trailing: allowed
                              ? const Icon(
                                  LucideIcons.chevronRight,
                                  size: 16,
                                  color: Color(0xFF94A3B8),
                                )
                              : Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFFDE68A),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        LucideIcons.lock,
                                        size: 11,
                                        color: Color(0xFFB45309),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        minimum?.label ?? 'Locked',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFB45309),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModulePill extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ModulePill({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primaryGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.white70,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            fontSize: 15,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}

class _PointsChip extends ConsumerWidget {
  const _PointsChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDesktop = MediaQuery.of(context).size.width >= 1100;
    return InkWell(
      onTap: () {
        ref
            .read(navigationProvider.notifier)
            .setModuleAndRoute(AppModule.payments, AppRoute.marketing);
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 10 : 6,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: AppColors.yellow.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.yellow.withValues(alpha: 0.3)),
        ),
        child: const Row(
          children: [
            Icon(LucideIcons.coins, color: AppColors.yellow, size: 16),
            SizedBox(width: 6),
            Text(
              '1,000 Pts',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BitToolIconWidget extends StatelessWidget {
  final double size;
  final Color color;

  const BitToolIconWidget({
    super.key,
    this.size = 20,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: BitToolIconPainter(color: color)),
    );
  }
}

class BitToolIconPainter extends CustomPainter {
  final Color color;
  const BitToolIconPainter({this.color = Colors.white});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    final radius = w * 0.095;
    final col1X = w * 0.22;
    final col2X = w * 0.50;
    final col3X = w * 0.78;

    // Col 1 (left): Dot top, Bar bottom
    canvas.drawCircle(Offset(col1X, h * 0.18), radius, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(col1X - radius, h * 0.38, col1X + radius, h * 0.82),
        Radius.circular(radius),
      ),
      paint,
    );

    // Col 2 (center): Center vertical bar
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(col2X - radius, h * 0.18, col2X + radius, h * 0.82),
        Radius.circular(radius),
      ),
      paint,
    );

    // Col 3 (right): Bar top, Dot bottom
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(col3X - radius, h * 0.18, col3X + radius, h * 0.62),
        Radius.circular(radius),
      ),
      paint,
    );
    canvas.drawCircle(Offset(col3X, h * 0.82), radius, paint);
  }

  @override
  bool shouldRepaint(covariant BitToolIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

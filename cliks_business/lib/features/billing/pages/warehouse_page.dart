import '../../subscription/models/subscription_limits.dart';
import '../../subscription/widgets/subscription_access_ui.dart';
import '../../subscription/providers/subscription_provider.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/pagination_controls.dart';
import '../../../core/widgets/safe_currency_text.dart';
import '../inventory_warehouses/models/warehouse_models.dart';
import '../inventory_warehouses/providers/warehouses_state_provider.dart';
import '../inventory_warehouses/widgets/goods_inward_receipt_dialog.dart';
import '../inventory_warehouses/widgets/warehouse_edit_dialog.dart';
import '../inventory_warehouses/widgets/warehouse_products_list_dialog.dart';
import '../inventory_warehouses/widgets/warehouse_registration_dialog.dart';

class WarehousePage extends ConsumerStatefulWidget {
  const WarehousePage({super.key});

  @override
  ConsumerState<WarehousePage> createState() => _WarehousePageState();
}

class _WarehousePageState extends ConsumerState<WarehousePage> {
  // 0: Registered Godowns & Locations
  // 1: Warehouse Stock Registry
  // 2: Goods Inward Historical logs
  int _activeTab = 1;
  int _godownsPage = 0;
  int _stockPage = 0;
  final TextEditingController _stockSearchCtrl = TextEditingController();
  final TextEditingController _inwardSearchCtrl = TextEditingController();

  @override
  void dispose() {
    _stockSearchCtrl.dispose();
    _inwardSearchCtrl.dispose();
    super.dispose();
  }

  bool _canRegisterWarehouse(WarehousesState state) =>
      ref.watch(currentSubscriptionLimitsProvider).valueOrNull
          ?.canRegisterWarehouse(state.warehouses.length) == true;

  Future<void> _openRegisterWarehouseDialog() async {
    if (!await confirmSubscriptionQuota(
      context, ref, BusinessQuota.warehouses,
      count: (_) async => (await ref.read(warehousesRepositoryProvider).fetchWarehouses(
        accountEmail: ref.read(currentSubscriptionScopeProvider).$1,
        branchId: allShowroomsForSubscriptionUsage,
      )).length,
    ) || !mounted) {
      return;
    }
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => const WarehouseRegistrationDialog(),
    );
  }

  void _openEditWarehouseDialog(WarehouseFacilityModel wh) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => WarehouseEditDialog(warehouse: wh),
    );
  }

  void _openGoodsInwardReceiptDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => const GoodsInwardReceiptDialog(),
    );
  }

  void _openWarehouseProductsModal(WarehouseFacilityModel wh) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => WarehouseProductsListDialog(warehouse: wh),
    );
  }

  Future<void> _confirmDeleteWarehouse(
    WarehouseFacilityModel wh,
    WarehousesState state,
  ) async {
    if (wh.isDefault) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Default warehouse cannot be deleted.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }
    if (state.hasStockInWarehouse(wh.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cannot delete "${wh.name}" because it still holds active inventory stock.',
          ),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }
    if (state.hasActiveTransfersInWarehouse(wh.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cannot delete "${wh.name}" while inter-warehouse transfers are in transit.',
          ),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Warehouse Facility',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Are you sure you want to delete "${wh.name}" (${wh.code})? Historical receipt logs referencing this facility remain preserved.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await ref.read(warehousesStateProvider.notifier).deleteWarehouse(wh);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Deleted "${wh.name}".'),
          backgroundColor: const Color(0xFF0F172A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(warehousesStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 700;
    final isDesktop =
        !isMobile || AppColors.isDesktopPlatform(context);

    if (isDesktop) {
      return _buildDesktopView(state, isMobile);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _buildHeroSummary(state, isMobile)
                .animate()
                .fadeIn(duration: 400.ms)
                .slideY(begin: -0.04, end: 0),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 6)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyTabNavDelegate(
              height: 48,
              child: Container(
                color: const Color(0xFFF8FAFC),
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: _buildMobileTabNav(),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 8)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 100),
            sliver: SliverToBoxAdapter(
              child: _buildActiveTabContent(state, true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopView(WarehousesState state, bool isMobile) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          isMobile ? 14 : 24,
          isMobile ? 14 : 20,
          isMobile ? 14 : 24,
          isMobile ? 96 : 40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTopHeader(isMobile, state),
            const SizedBox(height: 18),
            _buildMetricCards(isMobile, state),
            const SizedBox(height: 20),
            _buildTabBar(isMobile),
            const SizedBox(height: 18),
            _buildActiveTabContent(state, isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTabContent(WarehousesState state, bool isMobile) {
    if (_activeTab == 0) return _buildGodownsTab(state);
    if (_activeTab == 1) return _buildStockRegistryTab(state, isMobile);
    return _buildGoodsInwardAuditTab(state, isMobile);
  }

  Widget _buildHeroSummary(WarehousesState state, bool isMobile) {
    return Container(
      margin: EdgeInsets.fromLTRB(
        isMobile ? 14 : 24,
        isMobile ? 12 : 16,
        isMobile ? 14 : 24,
        0,
      ),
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
                      child: const Icon(
                        LucideIcons.warehouse,
                        color: Colors.white,
                        size: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'WAREHOUSE LOGISTICS & GODOWNS',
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: state.activeGodownCount > 0
                            ? const Color(0xFF4ADE80)
                            : const Color(0xFFFBBF24),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      state.activeGodownCount > 0
                          ? '${state.activeGodownCount} ACTIVE'
                          : 'NO GODOWNS',
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (_canRegisterWarehouse(state))
              _buildHeroActionButton(
                label: 'Register Warehouse',
                icon: LucideIcons.plus,
                onPressed: _openRegisterWarehouseDialog,
                isPrimary: true,
              ),
              _buildHeroActionButton(
                label: 'Goods Inward Receiving',
                icon: LucideIcons.packagePlus,
                onPressed: _openGoodsInwardReceiptDialog,
                isPrimary: false,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildHeroKpiChip(
                  'ACTIVE FACILITIES',
                  '${state.activeGodownCount} Active',
                ),
                const SizedBox(width: 8),
                _buildHeroKpiChip(
                  'MULTI-WAREHOUSE WORTH',
                  formatWarehouseInr(state.multiWarehouseWorth),
                ),
                const SizedBox(width: 8),
                _buildHeroKpiChip(
                  'ACTIVE SHIPMENTS',
                  '${state.activeShipmentsCount} In Transit',
                ),
                const SizedBox(width: 8),
                _buildHeroKpiChip(
                  'INWARD RECEIPTS AUDIT',
                  state.inwardError != null
                      ? 'Unavailable'
                      : '${state.inwardReceiptsCount} Records',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    required bool isPrimary,
  }) {
    return Material(
      color: isPrimary ? Colors.white : Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: isPrimary
                ? null
                : Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: isPrimary ? AppColors.primaryGreen : Colors.white,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isPrimary ? AppColors.primaryGreen : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroKpiChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.7),
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileTabNav() {
    final tabs = [
      ('Registered Godowns', LucideIcons.warehouse),
      ('Stock Registry', LucideIcons.layers),
      ('Goods Inward Audit', LucideIcons.fileText),
    ];

    return Container(
      height: 44,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final isSelected = _activeTab == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _activeTab = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryGreen
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Text(
                  tabs[i].$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color:
                        isSelected ? Colors.white : const Color(0xFF64748B),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildTopHeader(bool isMobile, WarehousesState state) {
    final refreshBtn = OutlinedButton.icon(
      onPressed: () => ref.read(warehousesStateProvider.notifier).refreshAll(),
      icon: const Icon(LucideIcons.refreshCw, size: 13),
      label: const Text(
        'Refresh',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF334155),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.warehouse,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Warehouse, Godowns & Logistics',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              refreshBtn,
              _buildHeaderActionButton(
                label: 'Goods Inward Receiving',
                icon: LucideIcons.truck,
                color: const Color(0xFFE11D48),
                borderColor: const Color(0xFFFDA4AF),
                bgColor: const Color(0xFFFFF1F2),
                onPressed: _openGoodsInwardReceiptDialog,
              ),
              if (_canRegisterWarehouse(state))
              ElevatedButton.icon(
                onPressed: _openRegisterWarehouseDialog,
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text(
                  'Register Warehouse',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE11D48),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFE11D48),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            LucideIcons.warehouse,
            color: Colors.white,
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'Warehouse, Godowns & Logistics',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(width: 12),
        refreshBtn,
        const SizedBox(width: 10),
        _buildHeaderActionButton(
          label: 'Goods Inward Receiving',
          icon: LucideIcons.truck,
          color: const Color(0xFFE11D48),
          borderColor: const Color(0xFFFDA4AF),
          bgColor: const Color(0xFFFFF1F2),
          onPressed: _openGoodsInwardReceiptDialog,
        ),
        const SizedBox(width: 10),
        if (_canRegisterWarehouse(state))
        ElevatedButton.icon(
          onPressed: _openRegisterWarehouseDialog,
          icon: const Icon(LucideIcons.plus, size: 14),
          label: const Text(
            'Register Warehouse',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFE11D48),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required Color borderColor,
    required Color bgColor,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCards(bool isMobile, WarehousesState state) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final card1 = _buildSingleMetricCard(
          iconBadge: _badgeBox(
            const Color(0xFFFCE7F3),
            const Icon(LucideIcons.warehouse, size: 16, color: Color(0xFFDB2777)),
          ),
          mainValue: state.isLoadingWarehouses
              ? 'Loading...'
              : '${state.activeGodownCount} Active',
          subLabel: 'ACTIVE GODOWN FACILITIES',
          watermarkIcon: LucideIcons.warehouse,
          watermarkColor: const Color(0xFFFCE7F3),
          accentColor: const Color(0xFFDB2777),
        );

        final card2 = _buildSingleMetricCard(
          iconBadge: _badgeBox(
            const Color(0xFFDCFCE7),
            const Text(
              '₹',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF16A34A),
              ),
            ),
          ),
          mainValue: state.isLoadingStocks
              ? 'Loading...'
              : formatWarehouseInr(state.multiWarehouseWorth),
          subLabel: 'MULTI-WAREHOUSE WORTH',
          watermarkText: '₹',
          watermarkColor: const Color(0xFFDCFCE7),
          accentColor: const Color(0xFF16A34A),
        );

        final card3 = _buildSingleMetricCard(
          iconBadge: _badgeBox(
            const Color(0xFFFEF3C7),
            const Icon(LucideIcons.truck, size: 16, color: Color(0xFFD97706)),
          ),
          mainValue: state.isLoadingStocks
              ? 'Loading...'
              : '${state.activeShipmentsCount} In Transit (${state.activeShipmentsQty})',
          subLabel: 'ACTIVE SHIPMENTS',
          watermarkIcon: LucideIcons.truck,
          watermarkColor: const Color(0xFFFEF3C7),
          accentColor: const Color(0xFFD97706),
        );

        final card4 = _buildSingleMetricCard(
          iconBadge: _badgeBox(
            const Color(0xFFF3E8FF),
            const Icon(
              LucideIcons.fileText,
              size: 16,
              color: Color(0xFF9333EA),
            ),
          ),
          mainValue: state.isLoadingInward
              ? 'Loading...'
              : (state.inwardError != null
                  ? 'Unavailable'
                  : '${state.inwardReceiptsCount} Records'),
          subLabel: 'INWARD RECEIPTS AUDITED',
          watermarkIcon: LucideIcons.fileText,
          watermarkColor: const Color(0xFFF3E8FF),
          accentColor: const Color(0xFF9333EA),
        );

        if (constraints.maxWidth < 650) {
          return Column(
            children: [
              card1,
              const SizedBox(height: 10),
              card2,
              const SizedBox(height: 10),
              card3,
              const SizedBox(height: 10),
              card4,
            ],
          );
        }

        if (constraints.maxWidth < 1100) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: card1),
                  const SizedBox(width: 12),
                  Expanded(child: card2),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: card3),
                  const SizedBox(width: 12),
                  Expanded(child: card4),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: card1),
            const SizedBox(width: 14),
            Expanded(child: card2),
            const SizedBox(width: 14),
            Expanded(child: card3),
            const SizedBox(width: 14),
            Expanded(child: card4),
          ],
        );
      },
    );
  }

  Widget _badgeBox(Color bg, Widget child) => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(child: child),
      );

  Widget _buildSingleMetricCard({
    required Widget iconBadge,
    required String mainValue,
    required String subLabel,
    IconData? watermarkIcon,
    String? watermarkText,
    required Color watermarkColor,
    required Color accentColor,
  }) {
    return AppCard(
      topAccentColor: accentColor,
      padding: const EdgeInsets.all(16),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (watermarkIcon != null)
            Positioned(
              right: -4,
              top: 4,
              child: Icon(
                watermarkIcon,
                size: 46,
                color: watermarkColor.withValues(alpha: 0.55),
              ),
            )
          else if (watermarkText != null)
            Positioned(
              right: 2,
              top: -4,
              child: Text(
                watermarkText,
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  color: watermarkColor.withValues(alpha: 0.7),
                ),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              iconBadge,
              const SizedBox(height: 12),
              SafeCurrencyText(
                formattedText: mainValue,
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.6,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(bool isMobile) {
    final tabs = [
      _TabConfig(
        title: 'Registered Godowns & Locations',
        icon: LucideIcons.warehouse,
        activeColor: const Color(0xFFE11D48),
      ),
      _TabConfig(
        title: 'Warehouse Stock Registry',
        icon: LucideIcons.layers,
        activeColor: const Color(0xFF2563EB),
      ),
      _TabConfig(
        title: 'Goods Inward Historical logs',
        icon: LucideIcons.fileText,
        activeColor: const Color(0xFF7C3AED),
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final tab = tabs[index];
          final isActive = _activeTab == index;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => setState(() => _activeTab = index),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isActive ? tab.activeColor : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          isActive ? tab.activeColor : const Color(0xFFE2E8F0),
                    ),
                    boxShadow: isActive
                        ? [
                            BoxShadow(
                              color: tab.activeColor.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : [],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tab.icon,
                        size: 14,
                        color:
                            isActive ? Colors.white : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        tab.title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              isActive ? FontWeight.bold : FontWeight.w600,
                          color: isActive
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 0: REGISTERED GODOWNS & LOCATIONS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildGodownsTab(WarehousesState state) {
    if (state.isLoadingWarehouses && state.warehouses.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (state.warehousesError != null && state.warehouses.isEmpty) {
      return _buildErrorBox(
        state.warehousesError!,
        onRetry: () =>
            ref.read(warehousesStateProvider.notifier).loadWarehouses(),
      );
    }

    if (state.warehouses.isEmpty) {
      return _buildEmptyBox(
        'No registered godown facilities found. Click "+ Register Warehouse" to add one.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount = 3;
        if (constraints.maxWidth < 750) {
          crossAxisCount = 1;
        } else if (constraints.maxWidth < 1120) {
          crossAxisCount = 2;
        }

        final itemWidth =
            (constraints.maxWidth - ((crossAxisCount - 1) * 16)) /
                crossAxisCount;

        final pagedWarehouses = PaginationControls.paginate(
          state.warehouses,
          _godownsPage,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: pagedWarehouses.map((wh) {
                return SizedBox(
                  width: itemWidth,
                  child: _buildWarehouseCard(wh, state),
                );
              }).toList(),
            ),
            PaginationControls(
              totalItems: state.warehouses.length,
              currentPage: _godownsPage,
              itemLabel: 'warehouses',
              onPageChanged: (p) => setState(() => _godownsPage = p),
            ),
          ],
        );
      },
    );
  }

  Widget _buildWarehouseCard(
    WarehouseFacilityModel wh,
    WarehousesState state,
  ) {
    final occupied = state.occupiedUnitsForWarehouse(wh.id);
    final utilPct = wh.effectiveUtilizationPct(occupied);
    final utilText = utilPct != null
        ? 'CAPACITY UTILIZATION: ${utilPct.toStringAsFixed(utilPct == utilPct.roundToDouble() ? 0 : 1)}%'
        : (wh.capacity > 0
            ? 'MAX CAPACITY: ${formatWarehouseInt(wh.capacity)} UNITS'
            : 'CAPACITY: UNAVAILABLE');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: wh.isActive
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  wh.code.isNotEmpty ? wh.code : 'WH-${wh.id}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: wh.isActive
                        ? const Color(0xFF166534)
                        : const Color(0xFF475569),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFDBEAFE),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  utilText,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  wh.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              if (wh.isDefault)
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'DEFAULT',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
              if (!wh.isActive)
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'INACTIVE',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            wh.capacity > 0
                ? 'Capacity: ${formatWarehouseInt(wh.capacity)} units'
                : 'Capacity: —',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 12),
          _cardInfoRow(LucideIcons.mapPin, wh.displayAddress, maxLines: 2),
          const SizedBox(height: 8),
          _cardInfoRow(
            LucideIcons.user,
            wh.contactPerson.isNotEmpty ? wh.contactPerson : '—',
          ),
          const SizedBox(height: 8),
          _cardInfoRow(
            LucideIcons.phone,
            wh.phone.isNotEmpty ? wh.phone : '—',
          ),
          const SizedBox(height: 8),
          _cardInfoRow(
            LucideIcons.mail,
            wh.email.isNotEmpty ? wh.email : '—',
          ),
          const SizedBox(height: 16),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _openWarehouseProductsModal(wh),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      LucideIcons.layers,
                      size: 14,
                      color: Color(0xFF2563EB),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'View the List',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _openEditWarehouseDialog(wh),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEFCE8),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFFEF08A)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.pencil,
                          size: 12,
                          color: Color(0xFF854D0E),
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Edit',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF854D0E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _confirmDeleteWarehouse(wh, state),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFFFE4E6)),
                    ),
                    child: const Icon(
                      LucideIcons.trash2,
                      size: 14,
                      color: Color(0xFFEF4444),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cardInfoRow(IconData icon, String value, {int maxLines = 1}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 14, color: const Color(0xFF64748B)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF475569),
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: WAREHOUSE STOCK REGISTRY
  // ═══════════════════════════════════════════════════════════════
  Widget _buildStockRegistryTab(WarehousesState state, bool isMobile) {
    final filtered = state.filteredStocks;
    final notifier = ref.read(warehousesStateProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: isMobile ? double.infinity : 300,
              child: TextField(
                controller: _stockSearchCtrl,
                onChanged: notifier.setStockSearchQuery,
                decoration: InputDecoration(
                  hintText: 'Search product, SKU, warehouse, zone...',
                  hintStyle: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF94A3B8),
                  ),
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    size: 15,
                    color: Color(0xFF94A3B8),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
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
            ),
            if (state.warehouses.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: state.selectedWarehouseIdFilter ?? '',
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text(
                          'All Warehouses',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                      ...state.warehouses.map(
                        (w) => DropdownMenuItem(
                          value: w.id,
                          child: Text(
                            w.name,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      if (val == null || val.isEmpty) {
                        notifier.clearWarehouseFilter();
                      } else {
                        final match = state.warehouses.firstWhere(
                          (w) => w.id == val,
                        );
                        notifier.setWarehouseFilter(match);
                      }
                    },
                  ),
                ),
              ),
            if (state.selectedWarehouseIdFilter != null)
              InputChip(
                label: Text(
                  'Warehouse: ${state.selectedWarehouseNameFilter ?? state.selectedWarehouseIdFilter}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
                backgroundColor: const Color(0xFFEFF6FF),
                deleteIcon: const Icon(LucideIcons.x, size: 14),
                onDeleted: notifier.clearWarehouseFilter,
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (state.isLoadingStocks && state.stocks.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (state.stocksError != null && state.stocks.isEmpty)
          _buildErrorBox(
            state.stocksError!,
            onRetry: notifier.loadStocksAndTransfers,
          )
        else if (filtered.isEmpty)
          _buildEmptyBox('No warehouse stock records found.')
        else ...[
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final pagedStock = PaginationControls.paginate(
                  filtered,
                  _stockPage,
                );
                final isMacOS =
                    AppColors.isDesktopPlatform(context);
                if (isMobile && !isMacOS) {
                  return _buildMobileWarehouseStockCardList(pagedStock, state);
                }

                const minWidth = 980.0;
                final width = math.max(constraints.maxWidth, minWidth);

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF8FAFC),
                            border: Border(
                              bottom: BorderSide(color: Color(0xFFE5E7EB)),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 20,
                                child: _buildSortableHeader('WAREHOUSE FACILITY'),
                              ),
                              Expanded(
                                flex: 24,
                                child:
                                    _buildSortableHeader('PRODUCT DESCRIPTION'),
                              ),
                              Expanded(
                                flex: 16,
                                child: _buildSortableHeader('STORAGE ZONE'),
                              ),
                              Expanded(
                                flex: 13,
                                child: _buildSortableHeader('CURRENT STOCK'),
                              ),
                              Expanded(
                                flex: 12,
                                child: _buildSortableHeader('DAMAGED QTY'),
                              ),
                              Expanded(
                                flex: 12,
                                child: _buildSortableHeader('IN TRANSIT'),
                              ),
                              Expanded(
                                flex: 16,
                                child:
                                    _buildSortableHeader('SOURCING VALUATION'),
                              ),
                            ],
                          ),
                        ),
                        ...pagedStock.map((item) {
                          final prodMeta = state.productsById[item.productId];
                          final unit =
                              prodMeta?.unit ?? item.unit;
                          final zone = item.storageZone.isNotEmpty
                              ? item.storageZone
                              : (prodMeta?.storageZone ?? '');
                          final dmgText = item.damagedQty != null
                              ? '${item.damagedQty} $unit'
                              : '—';
                          final inTransit = state.inTransitQtyForRow(item);
                          final valuation =
                              item.effectiveValuation(prodMeta?.purchasePrice);

                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: Color(0xFFE5E7EB)),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 20,
                                  child: Text(
                                    item.warehouseName,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF065F46),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 24,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.productName,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      if (item.sku.isNotEmpty)
                                        Text(
                                          'SKU: ${item.sku}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    zone.isNotEmpty ? zone : 'Unassigned',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: zone.isNotEmpty
                                          ? const Color(0xFF0F172A)
                                          : const Color(0xFF94A3B8),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 13,
                                  child: Text(
                                    '${item.quantity} $unit',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 12,
                                  child: Text(
                                    dmgText,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 12,
                                  child: Text(
                                    '$inTransit $unit',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    valuation != null
                                        ? formatWarehouseInr(valuation)
                                        : '—',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF16A34A),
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
                );
              },
            ),
          ),
          PaginationControls(
            totalItems: filtered.length,
            currentPage: _stockPage,
            itemLabel: 'stock items',
            onPageChanged: (p) => setState(() => _stockPage = p),
          ),
        ],
      ],
    );
  }

  Widget _buildSortableHeader(String text) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF1E293B),
        letterSpacing: 0.3,
      ),
    );
  }

  Widget _buildMobileWarehouseStockCardList(
    List<WarehouseStockRowModel> items,
    WarehousesState state,
  ) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: items.map((item) {
          final prodMeta = state.productsById[item.productId];
          final unit = prodMeta?.unit ?? item.unit;
          final zone = item.storageZone.isNotEmpty
              ? item.storageZone
              : (prodMeta?.storageZone ?? 'Unassigned');
          final inTransit = state.inTransitQtyForRow(item);
          final valuation = item.effectiveValuation(prodMeta?.purchasePrice);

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
                        item.productName,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${item.quantity} $unit',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF16A34A),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.warehouseName} • Zone: $zone',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF065F46),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Dmg: ${item.damagedQty != null ? '${item.damagedQty} $unit' : '—'}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    Text(
                      'In Transit: $inTransit $unit',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    Text(
                      'Val: ${valuation != null ? formatWarehouseInr(valuation) : '—'}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF16A34A),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 2: GOODS INWARD HISTORICAL LOGS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildGoodsInwardAuditTab(WarehousesState state, bool isMobile) {
    final logs = state.filteredInwardReceipts;
    final notifier = ref.read(warehousesStateProvider.notifier);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Goods Inwards Audit Trail',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 280,
                  child: TextField(
                    controller: _inwardSearchCtrl,
                    onChanged: notifier.setInwardSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Search PO ref, product, staff...',
                      hintStyle: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF94A3B8),
                      ),
                      prefixIcon: const Icon(
                        LucideIcons.search,
                        size: 15,
                        color: Color(0xFF94A3B8),
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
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
                  ),
                ),
              ],
            ),
          ),
          if (state.isLoadingInward && state.inwardReceipts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.inwardError != null && state.inwardReceipts.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: _buildErrorBox(
                state.inwardError!,
                onRetry: notifier.loadInwardReceipts,
              ),
            )
          else if (logs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  'No goods inward receipt logs found.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isMacOS =
                    AppColors.isDesktopPlatform(context);
                if (isMobile && !isMacOS) {
                  return _buildMobileGoodsInwardCardList(logs);
                }

                const minWidth = 920.0;
                final width = math.max(constraints.maxWidth, minWidth);

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF8FAFC),
                            border: Border(
                              top: BorderSide(color: Color(0xFFE2E8F0)),
                              bottom: BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                flex: 14,
                                child: _TableHeaderText('Inward ID'),
                              ),
                              Expanded(
                                flex: 18,
                                child: _TableHeaderText('Purchase bill ref'),
                              ),
                              Expanded(
                                flex: 22,
                                child: _TableHeaderText('Product Description'),
                              ),
                              Expanded(
                                flex: 14,
                                child: _TableHeaderText('Received Qty'),
                              ),
                              Expanded(
                                flex: 16,
                                child: _TableHeaderText('Received By'),
                              ),
                              Expanded(
                                flex: 16,
                                child: _TableHeaderText('Date Received'),
                              ),
                              Expanded(
                                flex: 18,
                                child:
                                    _TableHeaderText('Destination Warehouse'),
                              ),
                            ],
                          ),
                        ),
                        ...logs.map((rc) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 15,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: Color(0xFFF1F5F9)),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 14,
                                  child: Text(
                                    rc.inwardCode,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF065F46),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 18,
                                  child: Text(
                                    rc.purchaseBillRef,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF334155),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 22,
                                  child: Text(
                                    rc.productDescription,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF065F46),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 14,
                                  child: Text(
                                    '${rc.receivedQty} ${rc.unit}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    rc.receivedBy,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    formatWarehouseDate(rc.dateReceived),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 18,
                                  child: Text(
                                    rc.destinationWarehouseName,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF0F172A),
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
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildMobileGoodsInwardCardList(List<GoodsInwardReceiptModel> items) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      child: Column(
        children: items.map((rc) {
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
                    Text(
                      rc.inwardCode,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF065F46),
                      ),
                    ),
                    Text(
                      formatWarehouseDate(rc.dateReceived),
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  rc.productDescription,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ref: ${rc.purchaseBillRef} • To: ${rc.destinationWarehouseName}',
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '+${rc.receivedQty} ${rc.unit}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF059669),
                      ),
                    ),
                    Text(
                      'By: ${rc.receivedBy}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildErrorBox(String message, {required VoidCallback onRetry}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFFDC2626)),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF15803D),
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyBox(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
        ),
      ),
    );
  }
}

class _TableHeaderText extends StatelessWidget {
  final String text;
  const _TableHeaderText(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: Color(0xFF475569),
      ),
    );
  }
}

class _TabConfig {
  final String title;
  final IconData icon;
  final Color activeColor;

  _TabConfig({
    required this.title,
    required this.icon,
    required this.activeColor,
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
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(covariant _StickyTabNavDelegate oldDelegate) {
    return height != oldDelegate.height || child != oldDelegate.child;
  }
}

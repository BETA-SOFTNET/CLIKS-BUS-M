import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../inventory_stock/models/stock_models.dart';
import '../inventory_stock/providers/stocks_state_provider.dart';
import '../inventory_stock/widgets/adjust_stock_counts_dialog.dart';
import '../inventory_stock/widgets/customer_purchase_records_dialog.dart';
import '../inventory_stock/widgets/stock_detail_view.dart';
import '../inventory_stock/widgets/stock_movement_history_dialog.dart';
import '../inventory_stock/widgets/stock_warehouse_transfer_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pagination_controls.dart';

class StockPage extends ConsumerStatefulWidget {
  const StockPage({super.key});

  @override
  ConsumerState<StockPage> createState() => _StockPageState();
}

class _StockPageState extends ConsumerState<StockPage> {
  int _activeTabIndex = 0;
  int _stockRegistryPage = 0;
  int _transfersPage = 0;
  int _batchesPage = 0;
  StockRecordModel? _selectedStock;
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _historySearchCtrl = TextEditingController();
  String _batchSearchQuery = '';

  bool _showStartingQtyCol = true;
  bool _showDailySalesCol = true;
  bool _showWeeklySalesCol = true;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _historySearchCtrl.dispose();
    super.dispose();
  }

  void _openAdjustStockDialog({StockRecordModel? initialStock}) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => AdjustStockCountsDialog(initialStock: initialStock),
    );
  }

  void _openWarehouseTransferDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => const StockWarehouseTransferDialog(),
    );
  }

  void _openMovementHistoryDialog(StockRecordModel stock) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => StockMovementHistoryDialog(stock: stock),
    );
  }

  void _openCustomerRecordsDialog(ProductDailySalesModel item) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => CustomerPurchaseRecordsDialog(productSales: item),
    );
  }

  void _showCustomizeViewDialog() {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: const Text(
            'Customize Columns',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CheckboxListTile(
                title: const Text('Starting Quantity'),
                value: _showStartingQtyCol,
                onChanged: (v) {
                  setModalState(() => _showStartingQtyCol = v ?? true);
                  setState(() {});
                },
              ),
              CheckboxListTile(
                title: const Text('Daily Sales'),
                value: _showDailySalesCol,
                onChanged: (v) {
                  setModalState(() => _showDailySalesCol = v ?? true);
                  setState(() {});
                },
              ),
              CheckboxListTile(
                title: const Text('Weekly Sales'),
                value: _showWeeklySalesCol,
                onChanged: (v) {
                  setModalState(() => _showWeeklySalesCol = v ?? true);
                  setState(() {});
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingTarget = ref.watch(pendingStockDetailTargetProvider);
    if (pendingTarget != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = ref.read(pendingStockDetailTargetProvider);
        if (current != null) {
          ref.read(pendingStockDetailTargetProvider.notifier).state = null;
          setState(() => _selectedStock = current);
        }
      });
    }

    if (_selectedStock != null) {
      return StockDetailView(
        initialStock: _selectedStock!,
        onBack: () => setState(() => _selectedStock = null),
      );
    }

    final state = ref.watch(stocksStateProvider);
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
              height: 50,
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

  Widget _buildDesktopView(StocksState state, bool isMobile) {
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTopHeader(state, isMobile),
            const SizedBox(height: 20),
            _buildMetricCards(state, isMobile),
            const SizedBox(height: 20),
            _buildTabBar(isMobile),
            const SizedBox(height: 16),
            _buildActiveTabContent(state, isMobile),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MOBILE HERO SUMMARY
  // ═══════════════════════════════════════════════════════════════
  Widget _buildHeroSummary(StocksState state, bool isMobile) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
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
                        LucideIcons.layers,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'STOCK & INVENTORY VALUATION',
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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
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
                          'LIVE ENGINE',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.greenAccent.shade100,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () =>
                        ref.read(stocksStateProvider.notifier).refreshAll(),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        LucideIcons.refreshCw,
                        size: 13,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildHeroKpiChip(
                  'Valuation',
                  formatInr(state.totalValuation),
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Low Stock',
                  '${state.lowStockAlertsCount}',
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'Warehouses',
                  '${state.warehousesRegisteredCount}',
                ),
                const SizedBox(width: 6),
                _buildHeroKpiChip(
                  'In-Transit',
                  '${state.inTransitQty}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openAdjustStockDialog(),
                  icon: const Icon(
                    LucideIcons.slidersHorizontal,
                    size: 13,
                    color: Colors.white,
                  ),
                  label: const Text(
                    'Adjust Stock',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                    backgroundColor: Colors.white.withValues(alpha: 0.1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _openWarehouseTransferDialog,
                  icon: const Icon(LucideIcons.arrowLeftRight, size: 13),
                  label: const Text(
                    'Transfer',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF166534),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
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

  Widget _buildHeroKpiChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildMobileTabNav() {
    const titles = [
      'Stock Registry & Valuation',
      'Warehouse Transfers',
      'Batches & Expiries',
      'Product Detail & Daily Selling History',
    ];
    return SizedBox(
      height: 38,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: Row(
          children: List.generate(titles.length, (i) {
            final active = _activeTabIndex == i;
            return GestureDetector(
              onTap: () => setState(() => _activeTabIndex = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFF166534) : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: active
                        ? const Color(0xFF166534)
                        : const Color(0xFFE5E7EB),
                  ),
                ),
                child: Text(
                  titles[i],
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: active ? FontWeight.bold : FontWeight.w600,
                    color: active ? Colors.white : const Color(0xFF374151),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // DESKTOP HEADER & KPI CARDS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildTopHeader(StocksState state, bool isMobile) {
    final titleBlock = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFF5F3FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDDD6FE)),
          ),
          child: const Icon(
            LucideIcons.layers,
            color: Color(0xFF7C3AED),
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'Stock & Inventory Valuation',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: state.isLoadingStocks
              ? null
              : () => ref.read(stocksStateProvider.notifier).refreshAll(),
          icon: const Icon(LucideIcons.refreshCw, size: 14),
          label: const Text('Refresh', style: TextStyle(fontSize: 12.5)),
        ),
        OutlinedButton.icon(
          onPressed: () => _openAdjustStockDialog(),
          icon: const Icon(LucideIcons.slidersHorizontal, size: 14),
          label: const Text(
            'Adjust Stock Counts',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
        ),
        ElevatedButton.icon(
          onPressed: _openWarehouseTransferDialog,
          icon: const Icon(LucideIcons.arrowLeftRight, size: 14),
          label: const Text(
            'Warehouse Transfer',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7C3AED),
            foregroundColor: Colors.white,
            elevation: 0,
          ),
        ),
      ],
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 16),
        Flexible(child: actions),
      ],
    );
  }

  Widget _buildMetricCards(StocksState state, bool isMobile) {
    final cards = [
      _buildSingleMetricCard(
        label: 'TOTAL INVENTORY VALUATION (COST BASIS)',
        value: formatInr(state.totalValuation),
        icon: LucideIcons.trendingUp,
        bg: const Color(0xFFF5F3FF),
        fg: const Color(0xFF7C3AED),
      ),
      _buildSingleMetricCard(
        label: 'LOW STOCK ALERTS',
        value: '${state.lowStockAlertsCount}',
        icon: LucideIcons.alertTriangle,
        bg: const Color(0xFFFEE2E2),
        fg: const Color(0xFFDC2626),
      ),
      _buildSingleMetricCard(
        label: 'WAREHOUSES REGISTERED',
        value: '${state.warehousesRegisteredCount}',
        icon: LucideIcons.warehouse,
        bg: const Color(0xFFECFDF5),
        fg: const Color(0xFF15803D),
      ),
      _buildSingleMetricCard(
        label: 'DYNAMIC IN-TRANSIT',
        value: '${state.inTransitQty} (${state.inTransitCount})',
        icon: LucideIcons.truck,
        bg: const Color(0xFFEFF6FF),
        fg: const Color(0xFF1D4ED8),
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 900 ? 4 : 2;
        const sp = 12.0;
        final w = (c.maxWidth - sp * (cols - 1)) / cols;
        return Wrap(
          spacing: sp,
          runSpacing: sp,
          children: cards.map((card) => SizedBox(width: w, child: card)).toList(),
        );
      },
    );
  }

  Widget _buildSingleMetricCard({
    required String label,
    required String value,
    required IconData icon,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: fg, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(bool isMobile) {
    const titles = [
      'Stock Registry & Valuation',
      'Warehouse Transfers',
      'Batches & Expiries',
      'Product Detail & Daily Selling History',
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: List.generate(titles.length, (i) {
          final active = _activeTabIndex == i;
          return GestureDetector(
            onTap: () => setState(() => _activeTabIndex = i),
            child: Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: active ? const Color(0xFF7C3AED) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: active
                      ? const Color(0xFF7C3AED)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Text(
                titles[i],
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : const Color(0xFF334155),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildActiveTabContent(StocksState state, bool isMobile) {
    switch (_activeTabIndex) {
      case 0:
        return _buildStockRegistryTab(state, isMobile);
      case 1:
        return _buildWarehouseTransfersTab(state, isMobile);
      case 2:
        return _buildBatchesExpiriesTab(state, isMobile);
      case 3:
        return _buildProductHistoryTab(state, isMobile);
      default:
        return _buildStockRegistryTab(state, isMobile);
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 0: STOCK REGISTRY & VALUATION
  // ═══════════════════════════════════════════════════════════════
  Widget _buildStockRegistryTab(StocksState state, bool isMobile) {
    final notifier = ref.read(stocksStateProvider.notifier);

    if (state.isLoadingStocks && state.stocks.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 56),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (state.stocksError != null && state.stocks.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Column(
          children: [
            Text(
              state.stocksError!,
              style: const TextStyle(color: Color(0xFF991B1B)),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => notifier.loadStocks(),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final warehouseIds = <String, String>{'All Warehouses': 'All Warehouses'};
    for (final w in state.warehouses) {
      warehouseIds[w.id] = w.name;
    }
    for (final s in state.stocks) {
      if (s.warehouseId.isNotEmpty) {
        warehouseIds.putIfAbsent(s.warehouseId, () => s.warehouseName);
      }
    }

    final currentWhFilter =
        warehouseIds.containsKey(state.selectedWarehouseFilter)
            ? state.selectedWarehouseFilter
            : 'All Warehouses';

    final filtered = state.filteredStocks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: isMobile ? double.infinity : 340,
              child: TextField(
                controller: _searchCtrl,
                onChanged: notifier.setSearchQuery,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search product, SKU, or warehouse...',
                  prefixIcon: const Icon(LucideIcons.search, size: 15),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: isMobile ? double.infinity : 220,
              child: DropdownButtonFormField<String>(
                value: currentWhFilter,
                isExpanded: true,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                items: warehouseIds.entries
                    .map(
                      (e) => DropdownMenuItem(
                        value: e.key,
                        child: Text(e.value, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) notifier.setWarehouseFilter(v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 48),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Text(
                'No stock records found.',
                style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
              ),
            ),
          )
        else ...[
          if (isMobile)
            _buildMobileStockRegistryCardList(
              PaginationControls.paginate(filtered, _stockRegistryPage),
              state,
            )
          else
            _buildDesktopStockTable(
              PaginationControls.paginate(filtered, _stockRegistryPage),
              state,
            ),
          PaginationControls(
            totalItems: filtered.length,
            currentPage: _stockRegistryPage,
            itemLabel: 'stock items',
            onPageChanged: (p) => setState(() => _stockRegistryPage = p),
          ),
        ],
      ],
    );
  }

  Widget _buildDesktopStockTable(
    List<StockRecordModel> filtered,
    StocksState state,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = math.max(1080.0, c.maxWidth);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: w,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    color: const Color(0xFFF8FAFC),
                    child: const Row(
                      children: [
                        Expanded(
                          flex: 24,
                          child: Text(
                            'PRODUCT DESCRIPTION',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 16,
                          child: Text(
                            'WAREHOUSE LOCATION',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 12,
                          child: Text(
                            'CURRENT STOCK',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 12,
                          child: Text(
                            'AVAILABLE STOCK',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 12,
                          child: Text(
                            'DAMAGED / EXPIRED',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 12,
                          child: Text(
                            'AVERAGE COST',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 14,
                          child: Text(
                            'TOTAL VALUATION',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 14,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              'ACTIONS',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...filtered.map((s) {
                    final prodMeta = state.productMetaFor(s);
                    final unit = prodMeta?.unit ?? s.unit;
                    final cost = s.effectiveUnitCost(prodMeta?.purchasePrice);
                    final valuation =
                        s.effectiveValuation(prodMeta?.purchasePrice);
                    final dmgQty = s.damagedQty ?? prodMeta?.damagedStock ?? 0;
                    final expQty = s.expiredQty ?? prodMeta?.expiredStock ?? 0;
                    final dmgExpText = '$dmgQty Dmg / $expQty Exp';
                    final availStock = s.availableStock ??
                        (s.quantity - dmgQty - expQty).clamp(0, s.quantity);
                    final minLvl = s.minStockLevel > 0
                        ? s.minStockLevel
                        : (prodMeta?.minStockLevel ?? 0);
                    final isLow = minLvl > 0 && availStock <= minLvl;
                    final whName = state.warehouseNameFor(s);
                    final rack = s.rackLocation.isNotEmpty
                        ? s.rackLocation
                        : (prodMeta?.rackLocation ?? '');
                    final whDisplay =
                        rack.isNotEmpty ? '$whName (Rack $rack)' : whName;

                    return InkWell(
                      onTap: () => setState(() => _selectedStock = s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Color(0xFFF1F5F9)),
                          ),
                        ),
                        child: Row(
                        children: [
                          Expanded(
                            flex: 24,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.productName,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (s.sku.isNotEmpty)
                                  Text(
                                    'SKU: ${s.sku}',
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
                              whDisplay,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: whName.toLowerCase().contains('damaged')
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF0F172A),
                                fontWeight: whName.toLowerCase().contains('damaged')
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              '${s.quantity} $unit',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: isLow
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              '$availStock $unit',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              dmgExpText,
                              style: TextStyle(
                                fontSize: 12,
                                color: (dmgQty > 0 || expQty > 0)
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF64748B),
                                fontWeight: (dmgQty > 0 || expQty > 0)
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              cost != null ? formatInr(cost) : '—',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Expanded(
                            flex: 14,
                            child: Text(
                              valuation != null ? formatInr(valuation) : '—',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 14,
                            child: Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 4,
                              children: [
                                IconButton(
                                  tooltip: 'Adjust Stock',
                                  icon: const Icon(
                                    LucideIcons.slidersHorizontal,
                                    size: 15,
                                    color: Color(0xFF15803D),
                                  ),
                                  onPressed: () =>
                                      _openAdjustStockDialog(initialStock: s),
                                ),
                                IconButton(
                                  tooltip: 'Movement History',
                                  icon: const Icon(
                                    LucideIcons.history,
                                    size: 15,
                                    color: Color(0xFF7C3AED),
                                  ),
                                  onPressed: () => _openMovementHistoryDialog(s),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    );
                  }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMobileStockRegistryCardList(
    List<StockRecordModel> items,
    StocksState state,
  ) {
    return Column(
      children: items.map((s) {
        final prodMeta = state.productsById[s.productId];
        final unit = prodMeta?.unit ?? s.unit;
        final valuation = s.effectiveValuation(prodMeta?.purchasePrice);

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            onTap: () => setState(() => _selectedStock = s),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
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
                  Expanded(
                    child: Text(
                      s.productName,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${s.quantity} $unit',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: s.isLowStock
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF15803D),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${s.warehouseName}${s.sku.isNotEmpty ? ' • SKU: ${s.sku}' : ''}',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Val: ${valuation != null ? formatInr(valuation) : '—'}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => _openAdjustStockDialog(initialStock: s),
                    child: const Text('Adjust', style: TextStyle(fontSize: 11)),
                  ),
                  OutlinedButton(
                    onPressed: () => _openMovementHistoryDialog(s),
                    child: const Text('History', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ],
          ),
        ),
        ),
        );
      }).toList(),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: WAREHOUSE TRANSFERS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildWarehouseTransfersTab(StocksState state, bool isMobile) {
    final transfers = state.transferMovements;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              const Text(
                'Warehouse Branch Transfers',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _openWarehouseTransferDialog,
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text(
                  'Transfer Stock',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (state.isLoadingHistory && transfers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (transfers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Text(
                  'No warehouse transfers recorded yet.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                ),
              ),
            )
          else ...[
            Column(
              children: PaginationControls.paginate(transfers, _transfersPage).map((t) {
                return ListTile(
                  dense: true,
                  leading: const Icon(
                    LucideIcons.arrowLeftRight,
                    size: 16,
                    color: Color(0xFF7C3AED),
                  ),
                  title: Text(
                    'TRF-${t.id} • ${t.productName.isNotEmpty ? t.productName : 'Product #${t.productId}'}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    '${t.fromWarehouseName.isNotEmpty ? t.fromWarehouseName : 'Source'} → ${t.toWarehouseName.isNotEmpty ? t.toWarehouseName : 'Dest'} • ${t.reason}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: Text(
                    '${t.quantity} (${t.status})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }).toList(),
            ),
            PaginationControls(
              totalItems: transfers.length,
              currentPage: _transfersPage,
              itemLabel: 'transfers',
              onPageChanged: (p) => setState(() => _transfersPage = p),
            ),
          ],
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 2: BATCHES & EXPIRIES
  // ═══════════════════════════════════════════════════════════════
  Widget _buildBatchesExpiriesTab(StocksState state, bool isMobile) {
    final notifier = ref.read(stocksStateProvider.notifier);
    final allBatches = state.effectiveBatches;
    final bq = _batchSearchQuery.trim().toLowerCase();
    final batches = state.filteredBatches.where((b) {
      if (bq.isEmpty) return true;
      return b.batchNumber.toLowerCase().contains(bq) ||
          b.productName.toLowerCase().contains(bq);
    }).toList();
    final now = DateTime.now();
    final expiringCount =
        allBatches.where((b) => b.isExpiringSoon(now)).length;
    final expiredCount = allBatches.where((b) => b.isExpired(now)).length;

    Widget batchFilterPill(String key, String label) {
      final selected = state.selectedBatchFilter == key;
      return InkWell(
        onTap: () => notifier.setBatchFilter(key),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  selected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      );
    }

    Widget batchSummaryCard({
      required String label,
      required String value,
      required Color bg,
      required Color border,
      required Color labelColor,
      required Color valueColor,
      required IconData icon,
    }) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 17, color: valueColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: labelColor,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: valueColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget buildBatchTable() {
      const hdrStyle = TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        color: Color(0xFF64748B),
        letterSpacing: 0.3,
      );
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(
                top: BorderSide(color: Color(0xFFE2E8F0)),
                bottom: BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            child: const Row(
              children: [
                Expanded(flex: 16, child: Text('BATCH NUMBER', style: hdrStyle)),
                Expanded(
                  flex: 26,
                  child: Text('PRODUCT DESCRIPTION', style: hdrStyle),
                ),
                Expanded(flex: 14, child: Text('MFG DATE', style: hdrStyle)),
                Expanded(flex: 14, child: Text('EXPIRY DATE', style: hdrStyle)),
                Expanded(flex: 12, child: Text('BATCH QTY', style: hdrStyle)),
                Expanded(
                  flex: 18,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text('DAYS TO EXPIRY / STATUS', style: hdrStyle),
                  ),
                ),
              ],
            ),
          ),
          ...PaginationControls.paginate(batches, _batchesPage).map((b) {
            final days = b.daysToExpiry(now);
            final String statusText;
            final Color pillBg;
            final Color pillFg;
            if (days == null) {
              statusText = 'No Expiry';
              pillBg = const Color(0xFFF1F5F9);
              pillFg = const Color(0xFF475569);
            } else if (days < 0) {
              statusText = 'Expired (${days.abs()}d ago)';
              pillBg = const Color(0xFFFEE2E2);
              pillFg = const Color(0xFFDC2626);
            } else if (days <= 120) {
              statusText = '$days Days Left';
              pillBg = const Color(0xFFFEF3C7);
              pillFg = const Color(0xFFB45309);
            } else {
              statusText = '$days Days Left';
              pillBg = const Color(0xFFDCFCE7);
              pillFg = const Color(0xFF15803D);
            }

            final meta = state.productsById[b.productId];
            final unit = meta?.unit ?? 'pcs';
            final expStr = b.expiryDate != null
                ? '${b.expiryDate!.year}-${b.expiryDate!.month.toString().padLeft(2, '0')}-${b.expiryDate!.day.toString().padLeft(2, '0')}'
                : 'N/A';
            final mfgStr = b.mfgDate != null
                ? '${b.mfgDate!.year}-${b.mfgDate!.month.toString().padLeft(2, '0')}-${b.mfgDate!.day.toString().padLeft(2, '0')}'
                : 'N/A';

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFF1F5F9)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 16,
                    child: Text(
                      b.batchNumber,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 26,
                    child: Text(
                      b.productName,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    flex: 14,
                    child: Text(
                      mfgStr,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 14,
                    child: Text(
                      expStr,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 12,
                    child: Text(
                      '${b.quantity} $unit',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 18,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          statusText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: pillFg,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Info Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              const Text(
                'Used for products that have batches and expiry dates, especially food, medicine, cosmetics, etc.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'Example: Milk Batch B102 → Expiry: 20-08-2026.',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Main Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                          Icon(
                            LucideIcons.layers,
                            size: 18,
                            color: Color(0xFF16A34A),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Batch-Wise & Expiry Tracking (FIFO Engine)',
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
                        'Track shelf life, FIFO dispatch priority, and expiry compliance for perishable products. Non-perishable goods are cleanly isolated.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      batchFilterPill(
                        'All Tracked Batches',
                        'All Tracked Batches (${allBatches.length})',
                      ),
                      batchFilterPill(
                        'Expiring Soon',
                        'Expiring Soon ($expiringCount)',
                      ),
                      batchFilterPill(
                        'Expired',
                        'Expired ($expiredCount)',
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (isMobile)
                Column(
                  children: [
                    batchSummaryCard(
                      label: 'PERISHABLE BATCHES',
                      value: '${allBatches.length} Tracked',
                      bg: const Color(0xFFECFDF5),
                      border: const Color(0xFFA7F3D0),
                      labelColor: const Color(0xFF15803D),
                      valueColor: const Color(0xFF15803D),
                      icon: LucideIcons.packageCheck,
                    ),
                    const SizedBox(height: 10),
                    batchSummaryCard(
                      label: 'EXPIRING ≤ 120 DAYS',
                      value: '$expiringCount Batches',
                      bg: const Color(0xFFFFFBEB),
                      border: const Color(0xFFFDE68A),
                      labelColor: const Color(0xFFB45309),
                      valueColor: const Color(0xFFB45309),
                      icon: LucideIcons.triangleAlert,
                    ),
                    const SizedBox(height: 10),
                    batchSummaryCard(
                      label: 'EXPIRED BATCHES',
                      value: '$expiredCount Batches',
                      bg: const Color(0xFFFEF2F2),
                      border: const Color(0xFFFECACA),
                      labelColor: const Color(0xFFDC2626),
                      valueColor: const Color(0xFFDC2626),
                      icon: LucideIcons.shieldAlert,
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: batchSummaryCard(
                        label: 'PERISHABLE BATCHES',
                        value: '${allBatches.length} Tracked',
                        bg: const Color(0xFFECFDF5),
                        border: const Color(0xFFA7F3D0),
                        labelColor: const Color(0xFF15803D),
                        valueColor: const Color(0xFF15803D),
                        icon: LucideIcons.packageCheck,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: batchSummaryCard(
                        label: 'EXPIRING ≤ 120 DAYS',
                        value: '$expiringCount Batches',
                        bg: const Color(0xFFFFFBEB),
                        border: const Color(0xFFFDE68A),
                        labelColor: const Color(0xFFB45309),
                        valueColor: const Color(0xFFB45309),
                        icon: LucideIcons.triangleAlert,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: batchSummaryCard(
                        label: 'EXPIRED BATCHES',
                        value: '$expiredCount Batches',
                        bg: const Color(0xFFFEF2F2),
                        border: const Color(0xFFFECACA),
                        labelColor: const Color(0xFFDC2626),
                        valueColor: const Color(0xFFDC2626),
                        icon: LucideIcons.shieldAlert,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              TextField(
                onChanged: (v) => setState(() => _batchSearchQuery = v),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search by batch number or product description...',
                  prefixIcon: const Icon(LucideIcons.search, size: 15),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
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
              const SizedBox(height: 16),
              if (batches.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(
                    child: Text(
                      'No tracked batches found.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    ),
                  ),
                )
              else ...[
                if (isMobile)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(width: 720, child: buildBatchTable()),
                  )
                else
                  buildBatchTable(),
                PaginationControls(
                  totalItems: batches.length,
                  currentPage: _batchesPage,
                  itemLabel: 'batches',
                  onPageChanged: (p) => setState(() => _batchesPage = p),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _batchStatPill(String label, String value, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 3: PRODUCT DETAIL & DAILY SELLING HISTORY
  // ═══════════════════════════════════════════════════════════════
  Widget _buildProductHistoryTab(StocksState state, bool isMobile) {
    final notifier = ref.read(stocksStateProvider.notifier);
    final salesRows = state.computeSalesHistory();
    final totalIntervalUnits =
        salesRows.fold<int>(0, (s, e) => s + e.intervalQty);
    final totalIntervalAmount =
        salesRows.fold<double>(0.0, (s, e) => s + e.intervalAmount);
    final trackedCount = state.totalCatalogProducts > 0
        ? state.totalCatalogProducts
        : (state.productsById.isNotEmpty
            ? state.productsById.length
            : salesRows.length);
    final intervalLabel = state.selectedIntervalDays == 1
        ? 'TODAY'
        : 'LAST ${state.selectedIntervalDays} DAYS';

    Widget kpiCard({
      required String title,
      required String value,
      String? subValue,
      required Color valueColor,
      required Color iconBg,
      required Color iconColor,
      required IconData icon,
    }) {
      return Container(
        padding: const EdgeInsets.all(16),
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
                    title,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF64748B),
                      letterSpacing: 0.4,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: valueColor,
                        ),
                      ),
                      if (subValue != null)
                        Text(
                          subValue,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: valueColor,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Info Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              const Text(
                'Track product starting stock, current stock, daily & weekly sales performance and customer purchase records.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'Example: iPhone 15: Sold 3 units today (₹2,40,000) • 5 Customers.',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // 3 KPI Cards
        if (isMobile)
          Column(
            children: [
              kpiCard(
                title: 'TRACKED CATALOG ITEMS',
                value: '$trackedCount Products',
                valueColor: const Color(0xFF0F172A),
                iconBg: const Color(0xFFF5F3FF),
                iconColor: const Color(0xFF7C3AED),
                icon: LucideIcons.layers,
              ),
              const SizedBox(height: 10),
              kpiCard(
                title: 'SELECTED INTERVAL ($intervalLabel)',
                value: '$totalIntervalUnits Units',
                subValue: '(${formatInr(totalIntervalAmount)})',
                valueColor: const Color(0xFF15803D),
                iconBg: const Color(0xFFECFDF5),
                iconColor: const Color(0xFF16A34A),
                icon: LucideIcons.trendingUp,
              ),
              const SizedBox(height: 10),
              kpiCard(
                title: 'WEEKLY SOLD VOLUME (7 DAYS)',
                value: '$totalIntervalUnits Units',
                subValue: '(${formatInr(totalIntervalAmount)})',
                valueColor: const Color(0xFF2563EB),
                iconBg: const Color(0xFFEFF6FF),
                iconColor: const Color(0xFF2563EB),
                icon: LucideIcons.shoppingBag,
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: kpiCard(
                  title: 'TRACKED CATALOG ITEMS',
                  value: '$trackedCount Products',
                  valueColor: const Color(0xFF0F172A),
                  iconBg: const Color(0xFFF5F3FF),
                  iconColor: const Color(0xFF7C3AED),
                  icon: LucideIcons.layers,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: kpiCard(
                  title: 'SELECTED INTERVAL ($intervalLabel)',
                  value: '$totalIntervalUnits Units',
                  subValue: '(${formatInr(totalIntervalAmount)})',
                  valueColor: const Color(0xFF15803D),
                  iconBg: const Color(0xFFECFDF5),
                  iconColor: const Color(0xFF16A34A),
                  icon: LucideIcons.trendingUp,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: kpiCard(
                  title: 'WEEKLY SOLD VOLUME (7 DAYS)',
                  value: '$totalIntervalUnits Units',
                  subValue: '(${formatInr(totalIntervalAmount)})',
                  valueColor: const Color(0xFF2563EB),
                  iconBg: const Color(0xFFEFF6FF),
                  iconColor: const Color(0xFF2563EB),
                  icon: LucideIcons.shoppingBag,
                ),
              ),
            ],
          ),
        const SizedBox(height: 14),
        // Table Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: isMobile ? double.infinity : 300,
                    child: TextField(
                      controller: _historySearchCtrl,
                      onChanged: notifier.setHistorySearchQuery,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search product details or customer...',
                        prefixIcon: const Icon(LucideIcons.search, size: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide:
                              const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: 160,
                        child: DropdownButtonFormField<int>(
                          value: state.selectedIntervalDays,
                          isExpanded: true,
                          decoration: InputDecoration(
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('Today')),
                            DropdownMenuItem(
                              value: 7,
                              child: Text('Interval: Last 7 Days'),
                            ),
                            DropdownMenuItem(
                              value: 30,
                              child: Text('Interval: Last 30 Days'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) notifier.setIntervalDays(v);
                          },
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _showCustomizeViewDialog,
                        icon: const Icon(LucideIcons.settings, size: 14),
                        label: const Text(
                          'Customize View',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (salesRows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'No product sales history found.',
                      style:
                          TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    ),
                  ),
                )
              else if (isMobile)
                Column(
                  children: salesRows.map((r) {
                    final inStock = r.currentStock > 0;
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
                                  r.productName,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: inStock
                                      ? const Color(0xFFDCFCE7)
                                      : const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  inStock ? 'In Stock' : 'Out of Stock',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: inStock
                                        ? const Color(0xFF15803D)
                                        : const Color(0xFFDC2626),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'SKU: ${r.sku.isNotEmpty ? r.sku : '—'} • Rate: ${formatInr(r.sellingPrice)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            children: [
                              Text(
                                'Starting: ${r.startingQuantity} Units',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Current: ${r.currentStock}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (_showDailySalesCol)
                                Text(
                                  'Daily: ${r.dailyQty} (${formatInr(r.dailyAmount)})',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: r.dailyQty > 0
                                        ? const Color(0xFF16A34A)
                                        : const Color(0xFF475569),
                                  ),
                                ),
                              if (_showWeeklySalesCol)
                                Text(
                                  'Weekly: ${r.intervalQty} (${formatInr(r.intervalAmount)})',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: r.intervalQty > 0
                                        ? const Color(0xFF2563EB)
                                        : const Color(0xFF475569),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () => _openCustomerRecordsDialog(r),
                            icon: const Icon(LucideIcons.users, size: 13),
                            label: Text(
                              'View Customers (${r.customers.length})',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                )
              else
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        border: Border(
                          top: BorderSide(color: Color(0xFFE2E8F0)),
                          bottom: BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            flex: 24,
                            child: Text(
                              'PRODUCT DETAILS',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                          const Expanded(
                            flex: 16,
                            child: Text(
                              'STARTING QUANTITY',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                          const Expanded(
                            flex: 15,
                            child: Text(
                              'CURRENT STOCK',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                          if (_showDailySalesCol)
                            const Expanded(
                              flex: 15,
                              child: Text(
                                'DAILY SALES (QTY / ₹)',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                          if (_showWeeklySalesCol)
                            const Expanded(
                              flex: 15,
                              child: Text(
                                'WEEKLY SALES (QTY / ₹)',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                          const Expanded(
                            flex: 15,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                'CUSTOMERS',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...salesRows.map((r) {
                      final inStock = r.currentStock > 0;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFF1F5F9)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 24,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.productName,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  RichText(
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    text: TextSpan(
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF64748B),
                                      ),
                                      children: [
                                        TextSpan(
                                          text:
                                              'SKU: ${r.sku.isNotEmpty ? r.sku : '—'} • Rate: ',
                                        ),
                                        TextSpan(
                                          text: formatInr(r.sellingPrice),
                                          style: const TextStyle(
                                            color: Color(0xFF16A34A),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 16,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${r.startingQuantity} Units',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const Text(
                                    'Initial Setup Stock',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 15,
                              child: Row(
                                children: [
                                  Text(
                                    '${r.currentStock}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: inStock
                                          ? const Color(0xFF0F172A)
                                          : const Color(0xFFDC2626),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: inStock
                                          ? const Color(0xFFDCFCE7)
                                          : const Color(0xFFFEE2E2),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      inStock ? 'In Stock' : 'Out of Stock',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: inStock
                                            ? const Color(0xFF15803D)
                                            : const Color(0xFFDC2626),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_showDailySalesCol)
                              Expanded(
                                flex: 15,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${r.dailyQty} Units',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: r.dailyQty > 0
                                            ? const Color(0xFF16A34A)
                                            : const Color(0xFF0F172A),
                                      ),
                                    ),
                                    Text(
                                      formatInr(r.dailyAmount),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: r.dailyQty > 0
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: r.dailyQty > 0
                                            ? const Color(0xFF16A34A)
                                            : const Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (_showWeeklySalesCol)
                              Expanded(
                                flex: 15,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${r.intervalQty} Units',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: r.intervalQty > 0
                                            ? const Color(0xFF2563EB)
                                            : const Color(0xFF0F172A),
                                      ),
                                    ),
                                    Text(
                                      formatInr(r.intervalAmount),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: r.intervalQty > 0
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: r.intervalQty > 0
                                            ? const Color(0xFF2563EB)
                                            : const Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Expanded(
                              flex: 15,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      _openCustomerRecordsDialog(r),
                                  icon: const Icon(
                                    LucideIcons.users,
                                    size: 13,
                                    color: Color(0xFF2563EB),
                                  ),
                                  label: Text(
                                    'View Customers (${r.customers.length})',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF2563EB),
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: const Color(0xFFEFF6FF),
                                    side: const BorderSide(
                                      color: Color(0xFFBFDBFE),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(9),
                                    ),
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
            ],
          ),
        ),
      ],
    );
  }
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
    return SizedBox(height: height, child: child);
  }

  @override
  bool shouldRebuild(covariant _StickyTabNavDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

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

class StockPage extends ConsumerStatefulWidget {
  const StockPage({super.key});

  @override
  ConsumerState<StockPage> createState() => _StockPageState();
}

class _StockPageState extends ConsumerState<StockPage> {
  int _activeTabIndex = 0;
  StockRecordModel? _selectedStock;
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _historySearchCtrl = TextEditingController();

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
        !isMobile || Theme.of(context).platform == TargetPlatform.macOS;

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
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F3FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.layers,
                  color: Color(0xFF7C3AED),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Stock & Inventory Valuation',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Real-time warehouse stock & transfers',
                      style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(LucideIcons.refreshCw, size: 16),
                onPressed: () =>
                    ref.read(stocksStateProvider.notifier).refreshAll(),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildHeroKpiChip(
                  'Valuation',
                  formatInr(state.totalValuation),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildHeroKpiChip(
                  'Low Stock',
                  '${state.lowStockAlertsCount}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildHeroKpiChip(
                  'Warehouses',
                  '${state.warehousesRegisteredCount}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildHeroKpiChip(
                  'In-Transit',
                  '${state.inTransitQty}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openAdjustStockDialog(),
                  icon: const Icon(LucideIcons.slidersHorizontal, size: 13),
                  label: const Text(
                    'Adjust Stock',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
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
                    backgroundColor: const Color(0xFF7C3AED),
                    foregroundColor: Colors.white,
                    elevation: 0,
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: List.generate(titles.length, (i) {
            final active = _activeTabIndex == i;
            return GestureDetector(
              onTap: () => setState(() => _activeTabIndex = i),
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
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
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : const Color(0xFF334155),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Stock & Inventory Valuation',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: 2),
              Text(
                'Real-time inventory engine, multi-warehouse branch transfers, batch expiries, FIFO valuation, and reorder levels.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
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
        else if (isMobile)
          _buildMobileStockRegistryCardList(filtered, state)
        else
          _buildDesktopStockTable(filtered, state),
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
                    final prodMeta = state.productsById[s.productId];
                    final unit = prodMeta?.unit ?? s.unit;
                    final cost = s.effectiveUnitCost(prodMeta?.purchasePrice);
                    final valuation =
                        s.effectiveValuation(prodMeta?.purchasePrice);
                    final dmgExpText =
                        (s.damagedQty == null && s.expiredQty == null)
                            ? '—'
                            : '${s.damagedQty ?? 0} / ${s.expiredQty ?? 0}';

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
                              s.warehouseName,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              '${s.quantity} $unit',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: s.isLowStock
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              '${s.effectiveAvailableStock} $unit',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              dmgExpText,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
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
          else
            Column(
              children: transfers.map((t) {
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
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 2: BATCHES & EXPIRIES
  // ═══════════════════════════════════════════════════════════════
  Widget _buildBatchesExpiriesTab(StocksState state, bool isMobile) {
    final notifier = ref.read(stocksStateProvider.notifier);
    final batches = state.filteredBatches;
    final now = DateTime.now();
    final expiringCount =
        state.batches.where((b) => b.isExpiringSoon(now)).length;
    final expiredCount = state.batches.where((b) => b.isExpired(now)).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Batch-Wise & Expiry Tracking (FIFO Engine)',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  'All Tracked Batches',
                  'Expiring Soon',
                  'Expired',
                ].map((f) {
                  return ChoiceChip(
                    label: Text(f, style: const TextStyle(fontSize: 11.5)),
                    selected: state.selectedBatchFilter == f,
                    onSelected: (_) => notifier.setBatchFilter(f),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _batchStatPill(
                    'Perishable Batches',
                    '${state.batches.length}',
                    const Color(0xFFEFF6FF),
                    const Color(0xFF1D4ED8),
                  ),
                  _batchStatPill(
                    'Expiring <= 120 Days',
                    '$expiringCount',
                    const Color(0xFFFEF3C7),
                    const Color(0xFFD97706),
                  ),
                  _batchStatPill(
                    'Expired Batches',
                    '$expiredCount',
                    const Color(0xFFFEE2E2),
                    const Color(0xFFDC2626),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (batches.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'No tracked batches found.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    ),
                  ),
                )
              else
                Column(
                  children: batches.map((b) {
                    return ListTile(
                      dense: true,
                      title: Text('${b.batchNumber} • ${b.productName}'),
                      subtitle: Text(
                        'Mfg: ${formatDisplayDate(b.mfgDate)} • Exp: ${formatDisplayDate(b.expiryDate)}',
                      ),
                      trailing: Text('${b.quantity}'),
                    );
                  }).toList(),
                ),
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
            runSpacing: 10,
            children: [
              const Text(
                'Product Detail & Daily Selling History',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: isMobile ? 160 : 200,
                    child: TextField(
                      controller: _historySearchCtrl,
                      onChanged: notifier.setHistorySearchQuery,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search product...',
                        prefixIcon: const Icon(LucideIcons.search, size: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 140,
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
                        DropdownMenuItem(value: 7, child: Text('Last 7 Days')),
                        DropdownMenuItem(value: 30, child: Text('Last 30 Days')),
                      ],
                      onChanged: (v) {
                        if (v != null) notifier.setIntervalDays(v);
                      },
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _showCustomizeViewDialog,
                    icon: const Icon(LucideIcons.columns3, size: 14),
                    label: const Text(
                      'Customize View',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _batchStatPill(
                'Tracked Catalog Items',
                '${state.totalCatalogProducts}',
                const Color(0xFFF5F3FF),
                const Color(0xFF7C3AED),
              ),
              _batchStatPill(
                'Selected Interval',
                state.selectedIntervalDays == 1
                    ? 'Today'
                    : 'Last ${state.selectedIntervalDays} Days',
                const Color(0xFFEFF6FF),
                const Color(0xFF1D4ED8),
              ),
              _batchStatPill(
                'Weekly Sold Volume',
                '$totalIntervalUnits units',
                const Color(0xFFECFDF5),
                const Color(0xFF15803D),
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
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                ),
              ),
            )
          else
            Column(
              children: salesRows.map((r) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.productName,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Stock: ${r.currentStock} ${r.unit}${_showDailySalesCol ? ' • Daily: ${r.dailyQty} (${formatInr(r.dailyAmount)})' : ''}${_showWeeklySalesCol ? ' • Interval: ${r.intervalQty} (${formatInr(r.intervalAmount)})' : ''}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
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
            ),
        ],
      ),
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

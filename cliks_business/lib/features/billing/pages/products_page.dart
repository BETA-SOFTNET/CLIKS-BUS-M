import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../widgets/app_ui_kit.dart';
import '../inventory_products/models/product_models.dart';
import '../inventory_products/providers/products_state_provider.dart';
import '../inventory_products/widgets/product_bulk_import_dialog.dart';
import '../inventory_products/widgets/product_form_dialog.dart';
import '../inventory_products/widgets/product_stock_adjustment_dialog.dart';
import '../../../core/theme/app_colors.dart';

class ProductsPage extends ConsumerStatefulWidget {
  const ProductsPage({super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<ProductsPage> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showAddProductDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => const ProductFormDialog(),
    );
  }

  void _showEditProductDialog(ProductModel product) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => ProductFormDialog(initialProduct: product),
    );
  }

  void _showBulkImportDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => const ProductBulkImportDialog(),
    );
  }

  void _showInductStockDialog(ProductModel product) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => ProductStockAdjustmentDialog(
        product: product,
        mode: StockAdjustmentMode.stockIn,
      ),
    );
  }

  void _showDepleteStockDialog(ProductModel product) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => ProductStockAdjustmentDialog(
        product: product,
        mode: StockAdjustmentMode.stockOut,
      ),
    );
  }

  Future<void> _exportCsv() async {
    try {
      final csv = await ref
          .read(productsStateProvider.notifier)
          .exportProductsCsv();
      await Clipboard.setData(ClipboardData(text: csv));
      if (mounted) {
        AppSnackbar.show(
          context,
          'Exported product catalog CSV to clipboard.',
          type: SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error,
        );
      }
    }
  }

  Future<void> _showDeleteDialog(ProductModel product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Product',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Are you sure you want to delete "${product.name}"? Transaction history will be preserved.',
          style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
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
      await ref.read(productsStateProvider.notifier).deleteProduct(product.id);
      if (mounted) {
        AppSnackbar.show(
          context,
          'Deleted product "${product.name}".',
          type: SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(productsStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 700;
    final isDesktop =
        !isMobile || AppColors.isDesktopPlatform(context);

    if (isDesktop) {
      return _buildDesktopView(context, state);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 76),
        child: FloatingActionButton.extended(
          onPressed: _showAddProductDialog,
          backgroundColor: const Color(0xFFE11D48),
          elevation: 4,
          icon: const Icon(LucideIcons.plus, color: Colors.white, size: 18),
          label: const Text(
            'Add Product',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _buildHeroSummary(
              state,
              isMobile,
            ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.04, end: 0),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 6)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyTabNavDelegate(
              height: 50,
              child: Container(
                color: const Color(0xFFF8F9FA),
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: _buildMobileTabNav(state),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 8)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 140),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSearchAndFilters(context, state, true),
                  const SizedBox(height: 12),
                  _buildProductsContent(state, screenWidth, isMobile: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopView(BuildContext context, ProductsState state) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;
          final isMobile = screenWidth < 700;

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 12 : 24,
              vertical: isMobile ? 12 : 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context, state, isMobile),
                const SizedBox(height: 22),
                _buildMetricCards(state, screenWidth),
                const SizedBox(height: 22),
                _buildSearchAndFilters(context, state, isMobile),
                const SizedBox(height: 20),
                _buildProductsContent(state, screenWidth, isMobile: false),
              ],
            ),
          );
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // MOBILE HERO SUMMARY CARD
  // ═══════════════════════════════════════════════════════════════
  Widget _buildHeroSummary(ProductsState state, bool isMobile) {
    final summary = state.summary;
    final valuation = summary != null
        ? formatInr(summary.stockValuation)
        : (state.isLoadingSummary ? '...' : '₹0');
    final lowStock = summary != null ? '${summary.lowStockCount}' : '0';
    final totalSkus = summary != null
        ? formatIndianInt(summary.totalProducts)
        : formatIndianInt(state.totalItems);
    final totalUnits = summary != null
        ? formatIndianQuantity(summary.totalPhysicalUnits)
        : '0';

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
                        LucideIcons.package,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'PRODUCTS & INVENTORY SUITE',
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
                          'LIVE CATALOG',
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
                        ref.read(productsStateProvider.notifier).refreshAll(),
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
                  InkWell(
                    onTap: _showBulkImportDialog,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        LucideIcons.uploadCloud,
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
                _buildHeroKpiChip('Valuation', valuation),
                const SizedBox(width: 6),
                _buildHeroKpiChip('Low Stock', lowStock),
                const SizedBox(width: 6),
                _buildHeroKpiChip('SKUs', totalSkus),
                const SizedBox(width: 6),
                _buildHeroKpiChip('Units', totalUnits),
              ],
            ),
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

  Widget _buildMobileTabNav(ProductsState state) {
    final notifier = ref.read(productsStateProvider.notifier);
    const tabs = [
      'All Stock Status',
      'In Stock',
      'Low Stock',
      'Out of Stock',
      'Unlimited',
    ];
    return SizedBox(
      height: 38,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: Row(
          children: tabs.map((status) {
            final isActive = state.selectedStatusFilter == status;
            return GestureDetector(
              onTap: () => notifier.setStatusFilter(status),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isActive ? const Color(0xFF166534) : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isActive
                        ? const Color(0xFF166534)
                        : const Color(0xFFE5E7EB),
                  ),
                ),
                child: Text(
                  status == 'All Stock Status' ? 'All Items' : status,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                    color: isActive ? Colors.white : const Color(0xFF374151),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 1. HEADER SECTION
  // ═══════════════════════════════════════════════════════════════
  Widget _buildHeader(
    BuildContext context,
    ProductsState state,
    bool isMobile,
  ) {
    final titleSection = Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1F2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFECDD3), width: 1.5),
          ),
          child: const Center(
            child: Icon(
              LucideIcons.package,
              color: Color(0xFFE11D48),
              size: 24,
            ),
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'Products & Inventory Suite',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.4,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    final refreshBtn = OutlinedButton.icon(
      onPressed: state.isLoadingProducts
          ? null
          : () => ref.read(productsStateProvider.notifier).refreshAll(),
      icon: const Icon(
        LucideIcons.refreshCw,
        size: 15,
        color: Color(0xFF334155),
      ),
      label: const Text(
        'Refresh',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF334155),
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    final exportBtn = OutlinedButton.icon(
      onPressed: _exportCsv,
      icon: const Icon(
        LucideIcons.download,
        size: 15,
        color: Color(0xFF334155),
      ),
      label: const Text(
        'Download Products (CSV)',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF334155),
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    final bulkImportBtn = OutlinedButton.icon(
      onPressed: _showBulkImportDialog,
      icon: const Icon(
        LucideIcons.uploadCloud,
        size: 16,
        color: Color(0xFFE11D48),
      ),
      label: const Text(
        'Bulk Import (CSV)',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFFE11D48),
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFFDA4AF), width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 0,
      ),
    );

    final addProductBtn = ElevatedButton.icon(
      onPressed: _showAddProductDialog,
      icon: const Icon(LucideIcons.plus, size: 16, color: Colors.white),
      label: const Text(
        'Add Product / Service',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF16A34A),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 0,
      ),
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (isMobile || c.maxWidth < 960) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              titleSection,
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [refreshBtn, exportBtn, bulkImportBtn, addProductBtn],
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: titleSection),
            const SizedBox(width: 16),
            Flexible(
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [refreshBtn, exportBtn, bulkImportBtn, addProductBtn],
              ),
            ),
          ],
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 2. METRIC STAT CARDS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildMetricCards(ProductsState state, double screenWidth) {
    final summary = state.summary;
    final valuationVal = summary != null
        ? formatInr(summary.stockValuation)
        : (state.isLoadingSummary ? '...' : '₹0');
    final lowStockVal = summary != null ? '${summary.lowStockCount}' : '0';
    final totalSkusVal = summary != null
        ? formatIndianInt(summary.totalProducts)
        : formatIndianInt(state.totalItems);
    final totalUnitsVal = summary != null
        ? formatIndianQuantity(summary.totalPhysicalUnits)
        : '0';

    final cards = [
      _buildSingleMetricCard(
        badgeIcon: LucideIcons.trendingUp,
        badgeBg: const Color(0xFFECFDF5),
        badgeColor: const Color(0xFF16A34A),
        value: valuationVal,
        label: 'STOCK VALUATION (COST)',
        watermarkColor: const Color(0xFFECFDF5).withValues(alpha: 0.5),
      ),
      _buildSingleMetricCard(
        badgeIcon: LucideIcons.alertTriangle,
        badgeBg: const Color(0xFFFEE2E2),
        badgeColor: const Color(0xFFEF4444),
        value: lowStockVal,
        label: 'LOW STOCK SKU ALERTS',
        watermarkColor: const Color(0xFFFEE2E2).withValues(alpha: 0.4),
      ),
      _buildSingleMetricCard(
        badgeIcon: LucideIcons.layers,
        badgeBg: const Color(0xFFDBEAFE),
        badgeColor: const Color(0xFF3B82F6),
        value: totalSkusVal,
        label: 'TOTAL CATALOG SKUS',
        watermarkColor: const Color(0xFFDBEAFE).withValues(alpha: 0.4),
      ),
      _buildSingleMetricCard(
        badgeIcon: LucideIcons.box,
        badgeBg: const Color(0xFFF3E8FF),
        badgeColor: const Color(0xFF9333EA),
        value: totalUnitsVal,
        label: 'TOTAL PHYSICAL UNITS',
        watermarkColor: const Color(0xFFF3E8FF).withValues(alpha: 0.4),
      ),
    ];

    if (screenWidth >= 1150) {
      return Row(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 16),
            Expanded(child: cards[i]),
          ],
        ],
      );
    } else if (screenWidth >= 650) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 16),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 16),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            cards[i],
          ],
        ],
      );
    }
  }

  Widget _buildSingleMetricCard({
    required IconData badgeIcon,
    required Color badgeBg,
    required Color badgeColor,
    required String value,
    required String label,
    required Color watermarkColor,
  }) {
    return Container(
      height: 132,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF1F5F9), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -18,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: watermarkColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Icon(badgeIcon, color: badgeColor, size: 18),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF94A3B8),
                        letterSpacing: 0.6,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 3. SEARCH & FILTERS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildSearchAndFilters(
    BuildContext context,
    ProductsState state,
    bool isMobile,
  ) {
    final notifier = ref.read(productsStateProvider.notifier);

    final searchInput = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.search, size: 17, color: Color(0xFF94A3B8)),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: notifier.setSearchQuery,
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF0F172A)),
              decoration: const InputDecoration(
                hintText: 'Search by product name, SKU, or barcode...',
                hintStyle: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_searchCtrl.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchCtrl.clear();
                notifier.setSearchQuery('');
              },
              child: const Icon(
                LucideIcons.x,
                size: 16,
                color: Color(0xFF94A3B8),
              ),
            ),
        ],
      ),
    );

    final statusDropdown = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: state.selectedStatusFilter,
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
          borderRadius: BorderRadius.circular(16),
          items: const [
            DropdownMenuItem(
              value: 'All Stock Status',
              child: Text('All Stock Status'),
            ),
            DropdownMenuItem(value: 'In Stock', child: Text('In Stock')),
            DropdownMenuItem(value: 'Low Stock', child: Text('Low Stock')),
            DropdownMenuItem(
              value: 'Out of Stock',
              child: Text('Out of Stock'),
            ),
            DropdownMenuItem(value: 'Unlimited', child: Text('Unlimited')),
          ],
          onChanged: (val) {
            if (val != null) notifier.setStatusFilter(val);
          },
        ),
      ),
    );

    final catOptions = state.categoryFilterOptions;
    final currentCat = catOptions.contains(state.selectedCategoryFilter)
        ? state.selectedCategoryFilter
        : 'All Categories';

    final categoryDropdown = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: currentCat,
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
          borderRadius: BorderRadius.circular(16),
          items: catOptions
              .map(
                (c) => DropdownMenuItem(
                  value: c,
                  child: Text(c, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) notifier.setCategoryFilter(val);
          },
        ),
      ),
    );

    if (isMobile) {
      final activeCount = (state.selectedStatusFilter != 'All Stock Status' ? 1 : 0) +
          (currentCat != 'All Categories' ? 1 : 0);
      final hasFilters = activeCount > 0;
      return Row(
        children: [
          Expanded(child: searchInput),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => _showProductFilterSheet(
              state: state,
              catOptions: catOptions,
              currentCat: currentCat,
            ),
            borderRadius: BorderRadius.circular(24),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: hasFilters ? const Color(0xFFECFDF5) : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: hasFilters
                      ? const Color(0xFF166534)
                      : const Color(0xFFE2E8F0),
                  width: 1.2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.slidersHorizontal,
                    size: 16,
                    color: hasFilters
                        ? const Color(0xFF166534)
                        : const Color(0xFF334155),
                  ),
                  if (hasFilters) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFF166534),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$activeCount',
                        style: const TextStyle(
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
      );
    }

    return Row(
      children: [
        Expanded(child: searchInput),
        const SizedBox(width: 14),
        SizedBox(width: 185, child: statusDropdown),
        const SizedBox(width: 12),
        SizedBox(width: 185, child: categoryDropdown),
      ],
    );
  }

  Future<void> _showProductFilterSheet({
    required ProductsState state,
    required List<String> catOptions,
    required String currentCat,
  }) async {
    final notifier = ref.read(productsStateProvider.notifier);
    const statusChoices = [
      'All Stock Status',
      'In Stock',
      'Low Stock',
      'Out of Stock',
      'Unlimited',
    ];
    String selectedStatus = state.selectedStatusFilter;
    String selectedCat = currentCat;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final hasAny = selectedStatus != 'All Stock Status' ||
                selectedCat != 'All Categories';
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
                          color: Color(0xFF166534),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Filter Products',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (hasAny)
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                selectedStatus = 'All Stock Status';
                                selectedCat = 'All Categories';
                              });
                              notifier.setStatusFilter('All Stock Status');
                              notifier.setCategoryFilter('All Categories');
                            },
                            child: const Text('Clear All'),
                          ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    const Text(
                      'STOCK STATUS',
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
                      children: statusChoices.map((s) {
                        final isSelected = s == selectedStatus;
                        return ChoiceChip(
                          label: Text(s),
                          selected: isSelected,
                          selectedColor: const Color(0xFFECFDF5),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? const Color(0xFF166534)
                                : const Color(0xFF334155),
                          ),
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFF166534)
                                : const Color(0xFFE2E8F0),
                          ),
                          onSelected: (_) {
                            setSheetState(() => selectedStatus = s);
                            notifier.setStatusFilter(s);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'CATEGORY',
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
                      children: catOptions.map((c) {
                        final isSelected = c == selectedCat;
                        return ChoiceChip(
                          label: Text(c),
                          selected: isSelected,
                          selectedColor: const Color(0xFFECFDF5),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? const Color(0xFF166534)
                                : const Color(0xFF334155),
                          ),
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFF166534)
                                : const Color(0xFFE2E8F0),
                          ),
                          onSelected: (_) {
                            setSheetState(() => selectedCat = c);
                            notifier.setCategoryFilter(c);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF166534),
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
              ),
            );
          },
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 4. PRODUCTS CONTENT (LOADING / ERROR / EMPTY / TABLE OR CARDS)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildProductsContent(
    ProductsState state,
    double screenWidth, {
    required bool isMobile,
  }) {
    if (state.isLoadingProducts && state.products.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 56),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF1F5F9)),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (state.productsError != null && state.products.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Column(
          children: [
            const Icon(
              LucideIcons.alertCircle,
              size: 28,
              color: Color(0xFFDC2626),
            ),
            const SizedBox(height: 10),
            Text(
              state.productsError!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF991B1B)),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () =>
                  ref.read(productsStateProvider.notifier).loadProducts(),
              icon: const Icon(LucideIcons.refreshCw, size: 14),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final filtered = state.filteredProducts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isMobile)
          _buildMobileProductsCardList(filtered, state)
        else
          _buildTableCard(filtered, state, screenWidth),
        if (state.totalPages > 1) ...[
          const SizedBox(height: 14),
          _buildPaginationBar(state),
        ],
      ],
    );
  }

  Widget _buildPaginationBar(ProductsState state) {
    final notifier = ref.read(productsStateProvider.notifier);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Page ${state.page} of ${state.totalPages} (${formatIndianInt(state.totalItems)} total)',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
          ),
          Row(
            children: [
              OutlinedButton(
                onPressed: state.page > 1 && !state.isLoadingProducts
                    ? () => notifier.loadProducts(page: state.page - 1)
                    : null,
                child: const Text('Previous', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed:
                    state.page < state.totalPages && !state.isLoadingProducts
                    ? () => notifier.loadProducts(page: state.page + 1)
                    : null,
                child: const Text('Next', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTableCard(
    List<ProductModel> filtered,
    ProductsState state,
    double screenWidth,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF1F5F9), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: filtered.isEmpty
          ? _buildEmptyState()
          : LayoutBuilder(
              builder: (context, tableConstraints) {
                final tableWidth = max(1240.0, tableConstraints.maxWidth);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: SizedBox(
                    width: tableWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildTableHeader(),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: Color(0xFFF1F5F9),
                        ),
                        ...List.generate(filtered.length, (idx) {
                          return Column(
                            children: [
                              if (idx > 0)
                                const Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: Color(0xFFF1F5F9),
                                ),
                              _buildTableRow(filtered[idx], state),
                            ],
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

  Widget _buildMobileProductsCardList(
    List<ProductModel> items,
    ProductsState state,
  ) {
    if (items.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF1F5F9)),
        ),
        child: _buildEmptyState(),
      );
    }

    return Column(
      children: items.map((product) {
        final isLow =
            product.stockStatus == 'LOW STOCK' ||
            product.stockStatus == 'OUT OF STOCK';
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x04000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProductThumb(product, size: 38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                product.name,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (product.isService) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.zap,
                                      size: 10,
                                      color: Color(0xFF1D4ED8),
                                    ),
                                    SizedBox(width: 3),
                                    Text(
                                      'Service Offering',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF1D4ED8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${product.sku.isNotEmpty ? 'SKU: ${product.sku}' : product.code} • ${product.category}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildStatusBadge(product),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SELL / BUY',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${formatInr(product.sellingPrice)} / ${formatInr(product.purchasePrice)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            product.isService ? 'GST & SAC' : 'GST & HSN',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${product.gstRate}% • ${product.hsnCode.isNotEmpty ? product.hsnCode : '—'}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'STOCK',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          if (product.isService)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: const Color(0xFFBFDBFE),
                                ),
                              ),
                              child: const Text(
                                'No Stock',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            )
                          else
                            Text(
                              product.isUnlimited
                                  ? '∞'
                                  : '${product.stockQuantity} ${product.unit}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: isLow
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (!product.isService) ...[
                    OutlinedButton.icon(
                      onPressed: () => _showInductStockDialog(product),
                      icon: const Icon(
                        LucideIcons.plus,
                        size: 13,
                        color: Color(0xFF166534),
                      ),
                      label: const Text(
                        'Stock In',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF166534),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFFECFDF5),
                        side: const BorderSide(color: Color(0xFFA7F3D0)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showDepleteStockDialog(product),
                      icon: const Icon(
                        LucideIcons.minus,
                        size: 13,
                        color: Color(0xFFDC2626),
                      ),
                      label: const Text(
                        'Stock Out',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFFFEF2F2),
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                  IconButton(
                    icon: const Icon(
                      LucideIcons.pencil,
                      size: 16,
                      color: Color(0xFF475569),
                    ),
                    onPressed: () => _showEditProductDialog(product),
                  ),
                  IconButton(
                    icon: const Icon(
                      LucideIcons.trash2,
                      size: 16,
                      color: Color(0xFFDC2626),
                    ),
                    onPressed: () => _showDeleteDialog(product),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildProductThumb(ProductModel product, {double size = 40}) {
    final fallbackIcon = Icon(
      product.isService ? LucideIcons.zap : LucideIcons.package,
      size: 18,
      color: product.isService
          ? const Color(0xFF2563EB)
          : const Color(0xFF94A3B8),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: product.isService
            ? const Color(0xFFEFF6FF)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: product.isService
              ? const Color(0xFFBFDBFE)
              : const Color(0xFFE2E8F0),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: product.imageUrl.isNotEmpty
          ? Image.network(
              product.imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => fallbackIcon,
            )
          : fallbackIcon,
    );
  }

  Widget _buildTableHeader() {
    const headerStyle = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      color: Color(0xFF94A3B8),
      letterSpacing: 0.6,
    );

    return Container(
      color: const Color(0xFFFAFAFA),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: const Row(
        children: [
          Expanded(
            flex: 24,
            child: Text('PRODUCT DETAILS', style: headerStyle),
          ),
          Expanded(flex: 16, child: Text('CLASSIFICATION', style: headerStyle)),
          Expanded(flex: 14, child: Text('STOCK LEVEL', style: headerStyle)),
          Expanded(flex: 14, child: Text('PRICE', style: headerStyle)),
          Expanded(flex: 12, child: Text('GST & HSN', style: headerStyle)),
          Expanded(flex: 12, child: Text('STATUS', style: headerStyle)),
          Expanded(
            flex: 20,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('STOCK ACTIONS', style: headerStyle),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableRow(ProductModel product, ProductsState state) {
    final isBusy = state.busyProductIds.contains(product.id);
    final warehouseText = state.warehouseNameFor(product);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      color: Colors.white,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 24,
            child: Row(
              children: [
                _buildProductThumb(product, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: product.isService
                                  ? const Color(0xFFEFF6FF)
                                  : const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              product.isService
                                  ? 'Service Offering'
                                  : 'Physical Product',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: product.isService
                                    ? const Color(0xFF1D4ED8)
                                    : const Color(0xFF15803D),
                              ),
                            ),
                          ),
                          if (product.sku.isNotEmpty)
                            Text(
                              'SKU: ${product.sku}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          if (product.barcode.isNotEmpty)
                            Text(
                              product.barcode,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                        ],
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
                Builder(
                  builder: (_) {
                    var catLabel = product.category;
                    if ((catLabel.isEmpty || catLabel == 'Uncategorized') &&
                        product.categoryId != null) {
                      for (final c in state.categories) {
                        if (c.id == product.categoryId && c.name.isNotEmpty) {
                          catLabel = c.name;
                          break;
                        }
                      }
                    }
                    return Text(
                      catLabel.isNotEmpty ? catLabel : 'General',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E293B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    );
                  },
                ),
                const SizedBox(height: 2),
                Text(
                  product.brand.isNotEmpty
                      ? 'Brand: ${product.brand}'
                      : 'No Brand',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (warehouseText != '—') ...[
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.mapPin,
                        size: 11,
                        color: Color(0xFFEF4444),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          warehouseText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            flex: 14,
            child: product.isService
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.zap,
                              size: 11,
                              color: Color(0xFF1D4ED8),
                            ),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Service (No Stock)',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Unit: ${product.unit}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.isUnlimited
                            ? '∞ Unlimited'
                            : '${product.stockQuantity} ${product.unit}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Min: ${product.minStockLevel}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
          ),
          Expanded(
            flex: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatInr(product.sellingPrice),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Buy: ${formatInr(product.purchasePrice)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${product.gstRate}% GST',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${product.isService ? 'SAC' : 'HSN'}: ${product.hsnCode.isNotEmpty ? product.hsnCode : '—'}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 12,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _buildStatusBadge(product),
            ),
          ),
          Expanded(
            flex: 20,
            child: isBusy
                ? const Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (!product.isService) ...[
                        Tooltip(
                          message: 'Induct Stock (Stock In)',
                          child: InkWell(
                            onTap: () => _showInductStockDialog(product),
                            borderRadius: BorderRadius.circular(7),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: const Color(0xFF16A34A),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: const Icon(
                                LucideIcons.arrowUpRight,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        Tooltip(
                          message: 'Deplete Stock (Stock Out)',
                          child: InkWell(
                            onTap: () => _showDepleteStockDialog(product),
                            borderRadius: BorderRadius.circular(7),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: const Icon(
                                LucideIcons.arrowDownRight,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                      Tooltip(
                        message: 'Edit Product',
                        child: InkWell(
                          onTap: () => _showEditProductDialog(product),
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.pencil,
                              size: 14,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      ),
                      Tooltip(
                        message: 'Delete Product',
                        child: InkWell(
                          onTap: () => _showDeleteDialog(product),
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: const Color(0xFFFECACA),
                              ),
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
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(ProductModel product) {
    if (product.isService) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: const Text(
          'SERVICE',
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1D4ED8),
          ),
        ),
      );
    }

    final status = product.stockStatus;
    Color bg;
    Color fg;
    switch (status) {
      case 'UNLIMITED':
        bg = const Color(0xFFF3E8FF);
        fg = const Color(0xFF7C3AED);
        break;
      case 'OUT OF STOCK':
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFDC2626);
        break;
      case 'LOW STOCK':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFD97706);
        break;
      default:
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Icon(
              LucideIcons.package,
              size: 26,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'No products found',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Add a product or adjust your search and stock filters.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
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

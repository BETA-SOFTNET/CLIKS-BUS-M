import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pagination_controls.dart';
import '../../../widgets/app_ui_kit.dart';
import '../inventory_categories/models/category_models.dart';
import '../inventory_categories/providers/categories_state_provider.dart';
import '../inventory_categories/widgets/category_form_dialog.dart';
import '../inventory_categories/widgets/category_products_dialog.dart';

enum CategoryViewMode { cardGrid, treeView }

class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({super.key});

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  CategoryViewMode _viewMode = CategoryViewMode.cardGrid;
  final Set<String> _collapsedMainIds = {};
  int _categoriesPage = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openCreateCategoryDialog({CategoryModel? parentCategory}) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) =>
          CategoryFormDialog(initialParentCategory: parentCategory),
    );
  }

  void _openEditCategoryDialog(CategoryModel category) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => CategoryFormDialog(existingCategory: category),
    );
  }

  void _openViewProductsDialog(CategoryModel category) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => CategoryProductsDialog(category: category),
    );
  }

  Future<void> _confirmDeleteCategory(CategoryModel category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Category',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Are you sure you want to delete "${category.categoryName}"? Associated products will remain intact.',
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
      await ref
          .read(categoriesStateProvider.notifier)
          .deleteCategory(category.id);
      if (mounted) {
        AppSnackbar.show(
          context,
          'Category "${category.categoryName}" removed.',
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
    final state = ref.watch(categoriesStateProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;

    if (isMobile) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8F9FB),
        floatingActionButton: Padding(
          padding: const EdgeInsets.only(bottom: 84),
          child: FloatingActionButton.extended(
            onPressed: () => _openCreateCategoryDialog(),
            backgroundColor: const Color(0xFF166534),
            foregroundColor: Colors.white,
            elevation: 4,
            icon: const Icon(LucideIcons.plus, size: 16),
            label: const Text(
              'Add Category',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        body: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                  child: _buildMobileHeroSummary(state),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 160),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSearchAndControls(state, true),
                      const SizedBox(height: 14),
                      _buildMainContent(state, true),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTopHeader(state, isMobile),
            const SizedBox(height: 18),
            _buildMetricCards(state, isMobile),
            const SizedBox(height: 18),
            _buildSearchAndControls(state, isMobile),
            const SizedBox(height: 18),
            _buildMainContent(state, isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileHeroSummary(CategoriesState state) {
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
                        LucideIcons.folderTree,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'PRODUCT CATEGORIES',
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
                          'LIVE TREE',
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
                        ref.read(categoriesStateProvider.notifier).refreshAll(),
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
                _buildHeroChip('Categories', '${state.mainCategories.length}'),
                const SizedBox(width: 6),
                _buildHeroChip('Subcategories', '${state.subcategories.length}'),
                const SizedBox(width: 6),
                _buildHeroChip('Catalog Items', '${state.totalCatalogProducts}'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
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
    );
  }

  Widget _buildTopHeader(CategoriesState state, bool isMobile) {
    final titleBlock = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFA7F3D0)),
          ),
          child: const Icon(
            LucideIcons.folderTree,
            color: Color(0xFF15803D),
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'Product Categories & Subcategories',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.3,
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
          onPressed: state.isLoadingCategories
              ? null
              : () => ref.read(categoriesStateProvider.notifier).refreshAll(),
          icon: const Icon(
            LucideIcons.refreshCw,
            size: 14,
            color: Color(0xFF334155),
          ),
          label: const Text(
            'Refresh',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF334155),
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        ElevatedButton.icon(
          onPressed: () => _openCreateCategoryDialog(),
          icon: const Icon(LucideIcons.plus, size: 15, color: Colors.white),
          label: const Text(
            'Add Category',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF166534),
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleBlock,
          const SizedBox(height: 12),
          actions,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 16),
        actions,
      ],
    );
  }

  Widget _buildMetricCards(CategoriesState state, bool isMobile) {
    final cards = [
      _buildSummaryCard(
        label: 'MAIN CATEGORIES',
        value: '${state.mainCategories.length}',
        icon: LucideIcons.folder,
        bg: const Color(0xFFECFDF5),
        fg: const Color(0xFF15803D),
      ),
      _buildSummaryCard(
        label: 'SUBCATEGORIES',
        value: '${state.subcategories.length}',
        icon: LucideIcons.gitBranch,
        bg: const Color(0xFFEFF6FF),
        fg: const Color(0xFF1D4ED8),
      ),
      _buildSummaryCard(
        label: 'CATALOG PRODUCTS',
        value: '${state.totalCatalogProducts}',
        icon: LucideIcons.package,
        bg: const Color(0xFFF5F3FF),
        fg: const Color(0xFF7C3AED),
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            cards[i],
          ],
        ],
      );
    }

    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }

  Widget _buildSummaryCard({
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
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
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

  Widget _buildSearchAndControls(CategoriesState state, bool isMobile) {
    final notifier = ref.read(categoriesStateProvider.notifier);

    final searchBox = Container(
      height: 42,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: notifier.setSearchQuery,
        decoration: const InputDecoration(
          hintText: 'Search categories or subcategories...',
          hintStyle: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
          prefixIcon: Icon(
            LucideIcons.search,
            size: 16,
            color: Color(0xFF94A3B8),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        ),
      ),
    );

    final filterOpts = state.mainCategoryFilterOptions;
    final currentFilter = filterOpts.contains(state.selectedMainCategoryFilter)
        ? state.selectedMainCategoryFilter
        : 'All Main Categories';

    final filterDropdown = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: currentFilter,
          isExpanded: isMobile,
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 14,
            color: Color(0xFF64748B),
          ),
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
          items: filterOpts
              .map(
                (o) => DropdownMenuItem(
                  value: o,
                  child: Text(o, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) notifier.setMainCategoryFilter(v);
          },
        ),
      ),
    );

    final viewButtons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildViewButton(
          label: 'Card Grid',
          icon: LucideIcons.layoutGrid,
          active: _viewMode == CategoryViewMode.cardGrid,
          onTap: () => setState(() => _viewMode = CategoryViewMode.cardGrid),
        ),
        const SizedBox(width: 8),
        _buildViewButton(
          label: 'Tree View',
          icon: LucideIcons.gitFork,
          active: _viewMode == CategoryViewMode.treeView,
          onTap: () => setState(() => _viewMode = CategoryViewMode.treeView),
        ),
      ],
    );

    if (isMobile) {
      final hasFilter = currentFilter != 'All Main Categories';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: searchBox),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _showCategoryFilterSheet(
                  filterOpts: filterOpts,
                  currentFilter: currentFilter,
                  onSelected: notifier.setMainCategoryFilter,
                ),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: hasFilter ? const Color(0xFFECFDF5) : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: hasFilter
                          ? const Color(0xFF166534)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.slidersHorizontal,
                        size: 16,
                        color: hasFilter
                            ? const Color(0xFF166534)
                            : const Color(0xFF334155),
                      ),
                      if (hasFilter) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFF166534),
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
          ),
          const SizedBox(height: 10),
          viewButtons,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchBox),
        const SizedBox(width: 10),
        filterDropdown,
        const SizedBox(width: 10),
        viewButtons,
      ],
    );
  }

  Future<void> _showCategoryFilterSheet({
    required List<String> filterOpts,
    required String currentFilter,
    required ValueChanged<String> onSelected,
  }) async {
    String selected = currentFilter;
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
                          color: Color(0xFF166534),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Filter Categories',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (selected != 'All Main Categories')
                          TextButton(
                            onPressed: () {
                              setSheetState(
                                  () => selected = 'All Main Categories');
                              onSelected('All Main Categories');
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
                      'MAIN CATEGORY',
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
                      children: filterOpts.map((opt) {
                        final isSelected = opt == selected;
                        return ChoiceChip(
                          label: Text(opt),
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
                            setSheetState(() => selected = opt);
                            onSelected(opt);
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

  Widget _buildViewButton({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF166534) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? const Color(0xFF166534) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? Colors.white : const Color(0xFF475569),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainContent(CategoriesState state, bool isMobile) {
    if (state.isLoadingCategories && state.categories.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 64),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (state.categoriesError != null && state.categories.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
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
              state.categoriesError!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF991B1B)),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () =>
                  ref.read(categoriesStateProvider.notifier).refreshAll(),
              icon: const Icon(LucideIcons.refreshCw, size: 14),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final filteredMains = state.filteredMainCategories;
    if (filteredMains.isEmpty && state.orphanedSubcategories.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            const Icon(
              LucideIcons.folderOpen,
              size: 32,
              color: Color(0xFF94A3B8),
            ),
            const SizedBox(height: 12),
            const Text(
              'No categories found',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Create a main category or adjust your search filter.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => _openCreateCategoryDialog(),
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text('Add Category'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    final pagedMains = PaginationControls.paginate(filteredMains, _categoriesPage);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _viewMode == CategoryViewMode.treeView
            ? _buildTreeView(state, pagedMains)
            : _buildCardGrid(state, pagedMains),
        PaginationControls(
          totalItems: filteredMains.length,
          currentPage: _categoriesPage,
          itemLabel: 'categories',
          onPageChanged: (p) => setState(() => _categoriesPage = p),
        ),
      ],
    );
  }

  Widget _buildCardGrid(
    CategoriesState state,
    List<CategoryModel> mainCategories,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 1080 ? 3 : (w >= 640 ? 2 : 1);
        const spacing = 16.0;
        final cardWidth = (w - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: mainCategories
              .map(
                (cat) => SizedBox(
                  width: cardWidth,
                  child: _buildCategoryCard(state, cat),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildCategoryCard(CategoriesState state, CategoryModel category) {
    final children = state.childrenOf(category.id);
    final productCount = state.productCountFor(category);
    final isBusy = state.busyCategoryIds.contains(category.id);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x05000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cover Image Banner
          Stack(
            children: [
              Container(
                height: 130,
                width: double.infinity,
                color: const Color(0xFFDCFCE7),
                child: (category.imageUrl != null &&
                        category.imageUrl!.isNotEmpty)
                    ? Image.network(
                        category.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(
                            LucideIcons.folder,
                            size: 36,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      )
                    : const Center(
                        child: Icon(
                          LucideIcons.folder,
                          size: 36,
                          color: Color(0xFF15803D),
                        ),
                      ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Main Category',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: category.isActive
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF64748B),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    category.isActive ? 'Active' : 'Inactive',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        category.categoryName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$productCount Products',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  category.description.isNotEmpty
                      ? category.description
                      : 'No description provided.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'SUBCATEGORIES (${children.length})',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () =>
                          _openCreateCategoryDialog(parentCategory: category),
                      child: const Row(
                        children: [
                          Icon(
                            LucideIcons.plus,
                            size: 12,
                            color: Color(0xFF15803D),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Add Subcategory',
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
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: children.isEmpty
                      ? const Text(
                          'No subcategories yet.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF94A3B8),
                          ),
                        )
                      : Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: children.map((sub) {
                            return InkWell(
                              onTap: () => _openEditCategoryDialog(sub),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(0xFFCBD5E1),
                                  ),
                                ),
                                child: Text(
                                  '${sub.categoryName}${sub.isActive ? '' : ' (Inactive)'}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openEditCategoryDialog(category),
                      icon: const Icon(LucideIcons.image, size: 12),
                      label: const Text(
                        'Edit Name / Photo',
                        style: TextStyle(fontSize: 11),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openEditCategoryDialog(category),
                      icon: const Icon(LucideIcons.pencil, size: 12),
                      label: const Text(
                        'Edit Details',
                        style: TextStyle(fontSize: 11),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openViewProductsDialog(category),
                      icon: const Icon(LucideIcons.eye, size: 12),
                      label: const Text(
                        'View Products',
                        style: TextStyle(fontSize: 11),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFECFDF5),
                        foregroundColor: const Color(0xFF15803D),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                      ),
                    ),
                    if (isBusy)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      IconButton(
                        tooltip: 'Delete Category',
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 16,
                          color: Color(0xFFDC2626),
                        ),
                        onPressed: () => _confirmDeleteCategory(category),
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

  Widget _buildTreeView(
    CategoriesState state,
    List<CategoryModel> mainCategories,
  ) {
    final orphans = state.orphanedSubcategories;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...mainCategories.map((main) {
            final children = state.childrenOf(main.id);
            final isExpanded = !_collapsedMainIds.contains(main.id);
            final prodCount = state.productCountFor(main);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: IconButton(
                      icon: Icon(
                        isExpanded
                            ? LucideIcons.chevronDown
                            : LucideIcons.chevronRight,
                        size: 16,
                      ),
                      onPressed: () {
                        setState(() {
                          if (isExpanded) {
                            _collapsedMainIds.add(main.id);
                          } else {
                            _collapsedMainIds.remove(main.id);
                          }
                        });
                      },
                    ),
                    title: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          main.categoryName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: main.isActive
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            main.isActive ? 'Active' : 'Inactive',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: main.isActive
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                        Text(
                          '($prodCount products • ${children.length} subcategories)',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: 'Add Subcategory',
                          icon: const Icon(
                            LucideIcons.plusCircle,
                            size: 16,
                            color: Color(0xFF15803D),
                          ),
                          onPressed: () =>
                              _openCreateCategoryDialog(parentCategory: main),
                        ),
                        IconButton(
                          tooltip: 'Edit Category',
                          icon: const Icon(LucideIcons.pencil, size: 15),
                          onPressed: () => _openEditCategoryDialog(main),
                        ),
                        IconButton(
                          tooltip: 'Delete Category',
                          icon: const Icon(
                            LucideIcons.trash2,
                            size: 15,
                            color: Color(0xFFDC2626),
                          ),
                          onPressed: () => _confirmDeleteCategory(main),
                        ),
                      ],
                    ),
                  ),
                  if (isExpanded)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
                      child: children.isEmpty
                          ? const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'No subcategories under this main category.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            )
                          : Column(
                              children: children.map((sub) {
                                final subProdCount = state.productCountFor(sub);
                                return Container(
                                  margin: const EdgeInsets.only(top: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        LucideIcons.cornerDownRight,
                                        size: 14,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${sub.categoryName} ($subProdCount products)',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: sub.isActive
                                              ? const Color(0xFFDCFCE7)
                                              : const Color(0xFFE2E8F0),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          sub.isActive ? 'Active' : 'Inactive',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: sub.isActive
                                                ? const Color(0xFF15803D)
                                                : const Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        icon: const Icon(
                                          LucideIcons.eye,
                                          size: 14,
                                          color: Color(0xFF15803D),
                                        ),
                                        onPressed: () =>
                                            _openViewProductsDialog(sub),
                                      ),
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        icon: const Icon(
                                          LucideIcons.pencil,
                                          size: 14,
                                        ),
                                        onPressed: () =>
                                            _openEditCategoryDialog(sub),
                                      ),
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        icon: const Icon(
                                          LucideIcons.trash2,
                                          size: 14,
                                          color: Color(0xFFDC2626),
                                        ),
                                        onPressed: () =>
                                            _confirmDeleteCategory(sub),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                ],
              ),
            );
          }),
          if (orphans.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Unlinked Subcategories (Orphaned parent_id)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFFB45309),
              ),
            ),
            const SizedBox(height: 6),
            ...orphans.map(
              (o) => ListTile(
                dense: true,
                title: Text(o.categoryName),
                subtitle: Text('Parent ID: ${o.parentId}'),
                trailing: IconButton(
                  icon: const Icon(LucideIcons.pencil, size: 14),
                  onPressed: () => _openEditCategoryDialog(o),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

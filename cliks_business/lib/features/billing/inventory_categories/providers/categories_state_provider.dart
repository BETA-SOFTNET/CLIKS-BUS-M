import '../../../subscription/models/subscription_limits.dart';
import '../../../subscription/providers/subscription_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/category_models.dart';
import '../repositories/category_repository.dart';
import '../services/category_api_service.dart';

final categoryApiServiceProvider = Provider<CategoryApiService>((ref) {
  return CategoryApiService();
});

final categoriesRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(api: ref.watch(categoryApiServiceProvider));
});

@immutable
class CategoriesState {
  final String accountKey;
  final String? branchId;

  final List<CategoryModel> categories;
  final List<CategoryProductItem> catalogProducts;
  final int totalCatalogProducts;

  final bool isLoadingCategories;
  final bool isLoadingProducts;
  final bool isSubmitting;
  final Set<String> busyCategoryIds;

  final String? categoriesError;
  final String? productsError;

  final String searchQuery;
  final String selectedMainCategoryFilter;

  const CategoriesState({
    this.accountKey = '',
    this.branchId,
    this.categories = const [],
    this.catalogProducts = const [],
    this.totalCatalogProducts = 0,
    this.isLoadingCategories = false,
    this.isLoadingProducts = false,
    this.isSubmitting = false,
    this.busyCategoryIds = const {},
    this.categoriesError,
    this.productsError,
    this.searchQuery = '',
    this.selectedMainCategoryFilter = 'All Main Categories',
  });

  List<CategoryModel> get mainCategories =>
      categories.where((c) => c.isMainCategory).toList();

  List<CategoryModel> get subcategories =>
      categories.where((c) => !c.isMainCategory).toList();

  List<CategoryModel> childrenOf(String parentId) =>
      categories.where((c) => c.parentId == parentId).toList();

  List<CategoryModel> get orphanedSubcategories {
    final mainIds = mainCategories.map((c) => c.id).toSet();
    return subcategories
        .where((s) => s.parentId != null && !mainIds.contains(s.parentId))
        .toList();
  }

  List<CategoryProductItem> productsForCategory(CategoryModel cat) {
    return catalogProducts.where((p) {
      if (p.categoryId != null && p.categoryId!.isNotEmpty) {
        return p.categoryId == cat.id;
      }
      return p.categoryName.trim().toLowerCase() ==
          cat.categoryName.trim().toLowerCase();
    }).toList();
  }

  int productCountFor(CategoryModel cat) {
    if (cat.backendProductCount != null) return cat.backendProductCount!;
    return productsForCategory(cat).length;
  }

  List<CategoryProductItem> get uncategorizedProducts =>
      catalogProducts.where((p) => p.isUncategorized).toList();

  List<String> get mainCategoryFilterOptions {
    final list = <String>['All Main Categories'];
    for (final c in mainCategories) {
      if (!list.contains(c.categoryName)) list.add(c.categoryName);
    }
    return list;
  }

  List<CategoryModel> get filteredMainCategories {
    final q = searchQuery.trim().toLowerCase();
    final filter = selectedMainCategoryFilter.trim().toLowerCase();

    return mainCategories.where((main) {
      if (filter.isNotEmpty && filter != 'all main categories') {
        if (main.categoryName.trim().toLowerCase() != filter) return false;
      }
      if (q.isEmpty) return true;

      if (main.categoryName.toLowerCase().contains(q) ||
          main.description.toLowerCase().contains(q)) {
        return true;
      }
      final children = childrenOf(main.id);
      return children.any(
        (sub) =>
            sub.categoryName.toLowerCase().contains(q) ||
            sub.description.toLowerCase().contains(q),
      );
    }).toList();
  }

  CategoriesState copyWith({
    String? accountKey,
    String? branchId,
    bool clearBranchId = false,
    List<CategoryModel>? categories,
    List<CategoryProductItem>? catalogProducts,
    int? totalCatalogProducts,
    bool? isLoadingCategories,
    bool? isLoadingProducts,
    bool? isSubmitting,
    Set<String>? busyCategoryIds,
    String? categoriesError,
    bool clearCategoriesError = false,
    String? productsError,
    bool clearProductsError = false,
    String? searchQuery,
    String? selectedMainCategoryFilter,
  }) {
    return CategoriesState(
      accountKey: accountKey ?? this.accountKey,
      branchId: clearBranchId ? null : (branchId ?? this.branchId),
      categories: categories ?? this.categories,
      catalogProducts: catalogProducts ?? this.catalogProducts,
      totalCatalogProducts: totalCatalogProducts ?? this.totalCatalogProducts,
      isLoadingCategories: isLoadingCategories ?? this.isLoadingCategories,
      isLoadingProducts: isLoadingProducts ?? this.isLoadingProducts,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      busyCategoryIds: busyCategoryIds ?? this.busyCategoryIds,
      categoriesError: clearCategoriesError
          ? null
          : (categoriesError ?? this.categoriesError),
      productsError:
          clearProductsError ? null : (productsError ?? this.productsError),
      searchQuery: searchQuery ?? this.searchQuery,
      selectedMainCategoryFilter:
          selectedMainCategoryFilter ?? this.selectedMainCategoryFilter,
    );
  }
}

class CategoriesStateNotifier extends StateNotifier<CategoriesState> {
  final CategoryRepository _repo;
  final Ref _ref;
  int _generation = 0;

  CategoriesStateNotifier(this._repo, this._ref)
      : super(const CategoriesState()) {
    _listenToAccountAndBranch();
    _initAndLoad();
  }

  String _currentAccountEmail() =>
      _ref.read(activeAccountProvider).email.trim();

  String? _currentBranchId() => CategoryApiService.sanitizeBranchId(
        _ref.read(selectedShowroomScopeProvider),
      );

  void _listenToAccountAndBranch() {
    _ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
      if (prev?.email.trim() != next.email.trim() || prev?.id != next.id) {
        _resetAndReload();
      }
    });

    _ref.listen<String?>(selectedShowroomScopeProvider, (prev, next) {
      if (CategoryApiService.sanitizeBranchId(prev) !=
          CategoryApiService.sanitizeBranchId(next)) {
        _resetAndReload();
      }
    });
  }

  void _initAndLoad() {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(
      accountKey: email,
      branchId: branch,
      clearBranchId: branch == null,
    );
    Future.microtask(refreshAll);
  }

  void _resetAndReload() {
    _generation++;
    state = CategoriesState(
      accountKey: _currentAccountEmail(),
      branchId: _currentBranchId(),
    );
    refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadCategories(),
      loadCatalogProducts(),
    ]);
  }

  Future<void> loadCategories() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(
      isLoadingCategories: true,
      clearCategoriesError: true,
    );

    try {
      final list = await _repo.fetchCategories(
        accountEmail: email,
        branchId: branch,
      );
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        categories: list,
        isLoadingCategories: false,
        clearCategoriesError: true,
      );
    } catch (e) {
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        isLoadingCategories: false,
        categoriesError: _friendlyError(e),
      );
    }
  }

  Future<void> loadCatalogProducts({String search = ''}) async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(isLoadingProducts: true, clearProductsError: true);

    try {
      final res = await _repo.fetchProductsForCategories(
        page: 1,
        limit: 100,
        search: search,
        accountEmail: email,
        branchId: branch,
      );
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        catalogProducts: res.products,
        totalCatalogProducts: res.totalCatalogProducts,
        isLoadingProducts: false,
        clearProductsError: true,
      );
    } catch (e) {
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        isLoadingProducts: false,
        productsError: _friendlyError(e),
      );
    }
  }

  Future<CategoryModel> createCategory(Map<String, dynamic> payload) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      final isSubcategory = payload['parent_id'] != null;
      await _ref.read(subscriptionAccessProvider).requireTier(
        isSubcategory ? BusinessTier.standard : BusinessTier.micro,
        isSubcategory ? 'Subcategories' : 'Categories',
      );
      final created = await _repo.createCategory(
        payload,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await refreshAll();
      }
      return created;
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<CategoryModel> updateCategory(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(
      isSubmitting: true,
      busyCategoryIds: {...state.busyCategoryIds, id},
    );
    try {
      final isSubcategory = payload['parent_id'] != null;
      await _ref.read(subscriptionAccessProvider).requireTier(
        isSubcategory ? BusinessTier.standard : BusinessTier.micro,
        isSubcategory ? 'Subcategories' : 'Categories',
      );
      final updated = await _repo.updateCategory(
        id,
        payload,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(
          isSubmitting: false,
          busyCategoryIds: {...state.busyCategoryIds}..remove(id),
        );
        await refreshAll();
      }
      return updated;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isSubmitting: false,
          busyCategoryIds: {...state.busyCategoryIds}..remove(id),
        );
      }
      rethrow;
    }
  }

  Future<void> deleteCategory(String id) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(busyCategoryIds: {...state.busyCategoryIds, id});
    try {
      await _repo.deleteCategory(
        id,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(
          categories: state.categories.where((c) => c.id != id).toList(),
          busyCategoryIds: {...state.busyCategoryIds}..remove(id),
        );
        await refreshAll();
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          busyCategoryIds: {...state.busyCategoryIds}..remove(id),
        );
      }
      rethrow;
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setMainCategoryFilter(String filter) {
    state = state.copyWith(selectedMainCategoryFilter: filter);
  }

  static String _friendlyError(Object e) {
    if (e is CategoryApiException) return e.message;
    return e.toString();
  }
}

final categoriesStateProvider =
    StateNotifierProvider<CategoriesStateNotifier, CategoriesState>((ref) {
  return CategoriesStateNotifier(
    ref.watch(categoriesRepositoryProvider),
    ref,
  );
});

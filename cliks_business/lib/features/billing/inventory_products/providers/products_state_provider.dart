import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/account_provider.dart';
import '../../../../models/account_model.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/product_models.dart';
import '../repositories/product_repository.dart';
import '../services/product_api_service.dart';

final productApiServiceProvider = Provider<ProductApiService>((ref) {
  return ProductApiService();
});

final productsRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(api: ref.watch(productApiServiceProvider));
});

@immutable
class ProductsState {
  final String accountKey;
  final String? branchId;

  final List<ProductModel> products;
  final ProductDashboardSummaryModel? summary;
  final List<ProductCategoryOption> categories;
  final List<ProductWarehouseOption> warehouses;

  final int page;
  final int totalPages;
  final int totalItems;

  final bool isLoadingProducts;
  final bool isLoadingSummary;
  final bool isSubmitting;
  final Set<String> busyProductIds;

  final String? productsError;
  final String? summaryError;

  final String searchQuery;
  final String selectedStatusFilter;
  final String selectedCategoryFilter;

  const ProductsState({
    this.accountKey = '',
    this.branchId,
    this.products = const [],
    this.summary,
    this.categories = const [],
    this.warehouses = const [],
    this.page = 1,
    this.totalPages = 1,
    this.totalItems = 0,
    this.isLoadingProducts = false,
    this.isLoadingSummary = false,
    this.isSubmitting = false,
    this.busyProductIds = const {},
    this.productsError,
    this.summaryError,
    this.searchQuery = '',
    this.selectedStatusFilter = 'All Stock Status',
    this.selectedCategoryFilter = 'All Categories',
  });

  List<String> get categoryFilterOptions {
    final set = <String>{'All Categories'};
    for (final c in categories) {
      if (c.name.trim().isNotEmpty) set.add(c.name.trim());
    }
    for (final p in products) {
      if (p.category.trim().isNotEmpty && p.category != 'Uncategorized') {
        set.add(p.category.trim());
      }
    }
    return set.toList();
  }

  List<ProductModel> get filteredProducts {
    final sFilter = selectedStatusFilter.trim().toLowerCase();
    return products.where((p) {
      if (sFilter == 'in stock') {
        return p.stockStatus == 'IN STOCK';
      } else if (sFilter == 'low stock') {
        return p.stockStatus == 'LOW STOCK';
      } else if (sFilter == 'out of stock') {
        return p.stockStatus == 'OUT OF STOCK';
      } else if (sFilter == 'unlimited') {
        return p.stockStatus == 'UNLIMITED';
      }
      return true;
    }).toList();
  }

  String warehouseNameFor(ProductModel product) {
    final rawName = product.warehouseName.trim();
    final numericFromName = int.tryParse(rawName);
    if (rawName.isNotEmpty && numericFromName == null) {
      return rawName;
    }
    final lookupId = product.warehouseId ?? numericFromName;
    if (lookupId != null && lookupId > 0) {
      for (final w in warehouses) {
        if (w.id == lookupId) return w.name;
      }
      return 'Warehouse #$lookupId';
    }
    return '—';
  }

  ProductsState copyWith({
    String? accountKey,
    String? branchId,
    bool clearBranchId = false,
    List<ProductModel>? products,
    ProductDashboardSummaryModel? summary,
    bool clearSummary = false,
    List<ProductCategoryOption>? categories,
    List<ProductWarehouseOption>? warehouses,
    int? page,
    int? totalPages,
    int? totalItems,
    bool? isLoadingProducts,
    bool? isLoadingSummary,
    bool? isSubmitting,
    Set<String>? busyProductIds,
    String? productsError,
    bool clearProductsError = false,
    String? summaryError,
    bool clearSummaryError = false,
    String? searchQuery,
    String? selectedStatusFilter,
    String? selectedCategoryFilter,
  }) {
    return ProductsState(
      accountKey: accountKey ?? this.accountKey,
      branchId: clearBranchId ? null : (branchId ?? this.branchId),
      products: products ?? this.products,
      summary: clearSummary ? null : (summary ?? this.summary),
      categories: categories ?? this.categories,
      warehouses: warehouses ?? this.warehouses,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      totalItems: totalItems ?? this.totalItems,
      isLoadingProducts: isLoadingProducts ?? this.isLoadingProducts,
      isLoadingSummary: isLoadingSummary ?? this.isLoadingSummary,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      busyProductIds: busyProductIds ?? this.busyProductIds,
      productsError: clearProductsError
          ? null
          : (productsError ?? this.productsError),
      summaryError: clearSummaryError
          ? null
          : (summaryError ?? this.summaryError),
      searchQuery: searchQuery ?? this.searchQuery,
      selectedStatusFilter: selectedStatusFilter ?? this.selectedStatusFilter,
      selectedCategoryFilter:
          selectedCategoryFilter ?? this.selectedCategoryFilter,
    );
  }
}

class ProductsStateNotifier extends StateNotifier<ProductsState> {
  final ProductRepository _repo;
  final Ref _ref;
  int _generation = 0;
  Timer? _searchDebounce;

  ProductsStateNotifier(this._repo, this._ref) : super(const ProductsState()) {
    _listenToAccountAndBranch();
    _initAndLoad();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  String _currentAccountEmail() =>
      _ref.read(activeAccountProvider).email.trim();

  String? _currentBranchId() => ProductApiService.sanitizeBranchId(
    _ref.read(selectedShowroomScopeProvider),
  );

  void _listenToAccountAndBranch() {
    _ref.listen<AccountModel>(activeAccountProvider, (prev, next) {
      if (prev?.email.trim() != next.email.trim() || prev?.id != next.id) {
        _resetAndReload();
      }
    });

    _ref.listen<String?>(selectedShowroomScopeProvider, (prev, next) {
      if (ProductApiService.sanitizeBranchId(prev) !=
          ProductApiService.sanitizeBranchId(next)) {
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
    _searchDebounce?.cancel();
    state = ProductsState(
      accountKey: _currentAccountEmail(),
      branchId: _currentBranchId(),
    );
    refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([loadSummary(), loadProducts(page: 1), loadMetadata()]);
  }

  Future<void> loadSummary() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isLoadingSummary: true, clearSummaryError: true);

    try {
      final summary = await _repo.fetchDashboardSummary(
        accountEmail: email,
        branchId: branch,
      );
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        summary: summary,
        isLoadingSummary: false,
        clearSummaryError: true,
      );
    } catch (e) {
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        isLoadingSummary: false,
        summaryError: _friendlyError(e),
      );
    }
  }

  Future<void> loadProducts({int? page}) async {
    final gen = _generation;
    final targetPage = page ?? state.page;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    state = state.copyWith(isLoadingProducts: true, clearProductsError: true);

    try {
      final res = await _repo.fetchProductsPage(
        page: targetPage,
        limit: 50,
        search: state.searchQuery,
        category: state.selectedCategoryFilter,
        accountEmail: email,
        branchId: branch,
      );
      if (gen != _generation || !mounted) return;
      state = state.copyWith(
        products: res.products,
        page: res.page,
        totalPages: res.totalPages,
        totalItems: res.total,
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

  Future<void> loadMetadata() async {
    final gen = _generation;
    final email = _currentAccountEmail();
    final branch = _currentBranchId();

    final results = await Future.wait([
      _repo.fetchCategories(accountEmail: email, branchId: branch),
      _repo.fetchWarehouses(accountEmail: email, branchId: branch),
    ]);
    if (gen != _generation || !mounted) return;

    state = state.copyWith(
      categories: results[0] as List<ProductCategoryOption>,
      warehouses: results[1] as List<ProductWarehouseOption>,
    );
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) loadProducts(page: 1);
    });
  }

  void setStatusFilter(String status) {
    state = state.copyWith(selectedStatusFilter: status);
  }

  void setCategoryFilter(String category) {
    state = state.copyWith(selectedCategoryFilter: category);
    loadProducts(page: 1);
  }

  Future<ProductModel> createProduct(Map<String, dynamic> payload) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      final created = await _repo.createProduct(
        payload,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await Future.wait([loadProducts(page: 1), loadSummary()]);
      }
      return created;
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<ProductModel> updateProduct(
    String productId,
    Map<String, dynamic> payload,
  ) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(
      isSubmitting: true,
      busyProductIds: {...state.busyProductIds, productId},
    );
    try {
      final updated = await _repo.updateProduct(
        productId,
        payload,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(
          isSubmitting: false,
          busyProductIds: {...state.busyProductIds}..remove(productId),
        );
        await Future.wait([loadProducts(page: state.page), loadSummary()]);
      }
      return updated;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isSubmitting: false,
          busyProductIds: {...state.busyProductIds}..remove(productId),
        );
      }
      rethrow;
    }
  }

  Future<void> adjustStockQuantity(
    ProductModel product, {
    required int newStockQuantity,
  }) async {
    await updateProduct(
      product.id,
      product.toApiPayload(overrideStockQuantity: newStockQuantity),
    );
  }

  Future<void> deleteProduct(String productId) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(
      busyProductIds: {...state.busyProductIds, productId},
    );
    try {
      await _repo.deleteProduct(
        productId,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(
          products: state.products.where((p) => p.id != productId).toList(),
          busyProductIds: {...state.busyProductIds}..remove(productId),
        );
        await Future.wait([loadProducts(page: state.page), loadSummary()]);
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          busyProductIds: {...state.busyProductIds}..remove(productId),
        );
      }
      rethrow;
    }
  }

  Future<ProductImportResultModel> importProductsJson(
    List<Map<String, dynamic>> products,
  ) async {
    final email = _currentAccountEmail();
    final branch = _currentBranchId();
    state = state.copyWith(isSubmitting: true);
    try {
      final result = await _repo.importProductsJson(
        products,
        accountEmail: email,
        branchId: branch,
      );
      if (mounted) {
        state = state.copyWith(isSubmitting: false);
        await Future.wait([loadProducts(page: 1), loadSummary()]);
      }
      return result;
    } catch (e) {
      if (mounted) state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<String> exportProductsCsv() {
    return _repo.exportProductsCsv(
      accountEmail: _currentAccountEmail(),
      branchId: _currentBranchId(),
    );
  }

  Future<List<HsnSearchResultModel>> searchHsn(String query) {
    return _repo.searchHsn(
      query,
      accountEmail: _currentAccountEmail(),
      branchId: _currentBranchId(),
    );
  }

  static String _friendlyError(Object e) {
    if (e is ProductApiException) return e.message;
    return e.toString();
  }
}

final productsStateProvider =
    StateNotifierProvider<ProductsStateNotifier, ProductsState>((ref) {
      return ProductsStateNotifier(ref.watch(productsRepositoryProvider), ref);
    });

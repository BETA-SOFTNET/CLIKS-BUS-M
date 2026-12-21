import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/account_provider.dart';
import '../../../navigation/widgets/macos_showroom_menu_card.dart';
import '../models/barcode_models.dart';
import '../services/barcode_api_service.dart';

class BarcodeState {
  final String accountKey;
  final String branchScope;
  final int generation;
  final bool isLoading;
  final bool isBackfilling;
  final bool isSavingBarcode;
  final String? errorMessage;
  final List<BarcodeProductModel> products;
  final int? totalCatalogCount;
  final bool hasMoreThanLimit;
  final bool loadedFrom304Cache;
  final BarcodeProductModel? selectedProduct;

  const BarcodeState({
    this.accountKey = '',
    this.branchScope = 'All Showrooms',
    this.generation = 0,
    this.isLoading = false,
    this.isBackfilling = false,
    this.isSavingBarcode = false,
    this.errorMessage,
    this.products = const [],
    this.totalCatalogCount,
    this.hasMoreThanLimit = false,
    this.loadedFrom304Cache = false,
    this.selectedProduct,
  });

  factory BarcodeState.fresh({
    required String accountKey,
    required String branchScope,
    required int generation,
  }) {
    return BarcodeState(
      accountKey: accountKey,
      branchScope: branchScope,
      generation: generation,
    );
  }

  int get missingBarcodeCount =>
      products.where((p) => !p.hasAssignedBarcode).length;

  BarcodeState copyWith({
    String? accountKey,
    String? branchScope,
    int? generation,
    bool? isLoading,
    bool? isBackfilling,
    bool? isSavingBarcode,
    String? errorMessage,
    bool clearError = false,
    List<BarcodeProductModel>? products,
    int? totalCatalogCount,
    bool clearTotalCount = false,
    bool? hasMoreThanLimit,
    bool? loadedFrom304Cache,
    BarcodeProductModel? selectedProduct,
    bool clearSelectedProduct = false,
  }) {
    return BarcodeState(
      accountKey: accountKey ?? this.accountKey,
      branchScope: branchScope ?? this.branchScope,
      generation: generation ?? this.generation,
      isLoading: isLoading ?? this.isLoading,
      isBackfilling: isBackfilling ?? this.isBackfilling,
      isSavingBarcode: isSavingBarcode ?? this.isSavingBarcode,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      products: products ?? this.products,
      totalCatalogCount: clearTotalCount
          ? null
          : (totalCatalogCount ?? this.totalCatalogCount),
      hasMoreThanLimit: hasMoreThanLimit ?? this.hasMoreThanLimit,
      loadedFrom304Cache: loadedFrom304Cache ?? this.loadedFrom304Cache,
      selectedProduct: clearSelectedProduct
          ? null
          : (selectedProduct ?? this.selectedProduct),
    );
  }
}

final barcodeApiServiceProvider = Provider<BarcodeApiService>((ref) {
  return BarcodeApiService();
});

final barcodeStateProvider =
    StateNotifierProvider<BarcodeStateNotifier, BarcodeState>((ref) {
  final api = ref.watch(barcodeApiServiceProvider);
  final activeAccount = ref.watch(activeAccountProvider);
  final selectedBranch = ref.watch(selectedShowroomScopeProvider);
  final accountKey = activeAccount.email.trim().toLowerCase();
  final branchScope = selectedBranch.trim().isEmpty
      ? 'All Showrooms'
      : selectedBranch.trim();

  return BarcodeStateNotifier(
    api: api,
    accountKey: accountKey,
    branchScope: branchScope,
  );
});

class BarcodeStateNotifier extends StateNotifier<BarcodeState> {
  final BarcodeApiService api;
  int _generation = 0;

  BarcodeStateNotifier({
    required this.api,
    required String accountKey,
    required String branchScope,
  }) : super(
          BarcodeState.fresh(
            accountKey: accountKey,
            branchScope: branchScope,
            generation: 0,
          ),
        );

  String? get _accountEmail =>
      state.accountKey.isEmpty ? null : state.accountKey;
  String? get _branchId =>
      state.branchScope == 'All Showrooms' ? null : state.branchScope;

  void resetForContext({
    required String accountKey,
    required String branchScope,
  }) {
    final normalizedBranch =
        branchScope.trim().isEmpty ? 'All Showrooms' : branchScope.trim();
    api.invalidateCacheForContext(
      accountEmail: _accountEmail,
      branchId: _branchId,
    );
    _generation++;
    state = BarcodeState.fresh(
      accountKey: accountKey.trim().toLowerCase(),
      branchScope: normalizedBranch,
      generation: _generation,
    );
  }

  Future<void> loadProducts({bool forceRefresh = false}) async {
    final gen = _generation;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await api.getProducts(
        accountEmail: _accountEmail,
        branchId: _branchId,
        limit: 500,
        forceRefresh: forceRefresh,
      );
      if (gen != _generation) return;

      BarcodeProductModel? updatedSelected;
      if (state.selectedProduct != null) {
        final match = result.products.where(
          (p) => p.id == state.selectedProduct!.id,
        );
        updatedSelected = match.isNotEmpty ? match.first : null;
      }

      state = state.copyWith(
        isLoading: false,
        products: result.products,
        totalCatalogCount: result.totalCount,
        hasMoreThanLimit: result.hasMore,
        loadedFrom304Cache: result.fromCache304,
        selectedProduct: updatedSelected,
        clearSelectedProduct: updatedSelected == null,
      );
    } on BarcodeApiException catch (e) {
      if (gen != _generation) return;
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (e) {
      if (gen != _generation) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load products: $e',
      );
    }
  }

  void selectProduct(BarcodeProductModel? product) {
    state = state.copyWith(
      selectedProduct: product,
      clearSelectedProduct: product == null,
    );
  }

  Future<BarcodeBackfillResult> backfillMissingBarcodes() async {
    if (state.isBackfilling) {
      throw const BarcodeApiException(
        statusCode: 409,
        message: 'Barcode backfill is already in progress.',
      );
    }
    final gen = _generation;
    state = state.copyWith(isBackfilling: true, clearError: true);
    try {
      final result = await api.backfillMissingBarcodes(
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      if (gen != _generation) return result;
      state = state.copyWith(isBackfilling: false);
      await loadProducts(forceRefresh: true);
      return result;
    } catch (e) {
      if (gen == _generation) {
        state = state.copyWith(isBackfilling: false);
      }
      rethrow;
    }
  }

  Future<BarcodeAssignResult> saveBarcode({
    required String productId,
    required String barcode,
  }) async {
    if (state.isSavingBarcode) {
      throw const BarcodeApiException(
        statusCode: 409,
        message: 'Barcode save is already in progress.',
      );
    }
    final gen = _generation;
    state = state.copyWith(isSavingBarcode: true, clearError: true);
    try {
      final result = await api.assignProductBarcode(
        productId: productId,
        barcode: barcode,
        accountEmail: _accountEmail,
        branchId: _branchId,
      );
      if (gen != _generation) return result;
      final assignedCode =
          result.barcode.isNotEmpty ? result.barcode : barcode.trim();
      final updatedProducts = state.products
          .map(
            (p) => p.id == productId ? p.copyWith(barcode: assignedCode) : p,
          )
          .toList();
      final updatedSelected = state.selectedProduct?.id == productId
          ? state.selectedProduct!.copyWith(barcode: assignedCode)
          : state.selectedProduct;
      state = state.copyWith(
        isSavingBarcode: false,
        products: updatedProducts,
        selectedProduct: updatedSelected,
      );
      return result;
    } catch (e) {
      if (gen == _generation) {
        state = state.copyWith(isSavingBarcode: false);
      }
      rethrow;
    }
  }
}

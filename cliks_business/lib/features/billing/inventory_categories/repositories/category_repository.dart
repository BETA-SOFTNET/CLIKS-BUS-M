import '../models/category_models.dart';
import '../services/category_api_service.dart';

class CategoryRepository {
  final CategoryApiService api;

  CategoryRepository({CategoryApiService? api})
      : api = api ?? CategoryApiService();

  Future<List<CategoryModel>> fetchCategories({
    String? accountEmail,
    String? branchId,
  }) async {
    final decoded = await api.get(
      '/products/categories',
      accountEmail: accountEmail,
      branchId: branchId,
    );

    if (decoded is Map) {
      final data = decoded.containsKey('data') ? decoded['data'] : decoded;
      return CategoryModel.normalizeListResponse(data);
    }
    return CategoryModel.normalizeListResponse(decoded);
  }

  Future<CategoryModel> createCategory(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final decoded = await api.post(
      '/products/categories',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (decoded is Map) {
      final data = decoded['data'] is Map
          ? Map<String, dynamic>.from(decoded['data'] as Map)
          : Map<String, dynamic>.from(decoded);
      return CategoryModel.fromJson({...payload, ...data});
    }
    return CategoryModel.fromJson(payload);
  }

  Future<CategoryModel> updateCategory(
    String id,
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final decoded = await api.put(
      '/products/categories/$id',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (decoded is Map) {
      final data = decoded['data'] is Map
          ? Map<String, dynamic>.from(decoded['data'] as Map)
          : Map<String, dynamic>.from(decoded);
      return CategoryModel.fromJson({...payload, 'id': id, ...data});
    }
    return CategoryModel.fromJson({...payload, 'id': id});
  }

  Future<void> deleteCategory(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    await api.delete(
      '/products/categories/$id',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  /// Read-only dependency: fetches products from `GET /products` for
  /// `Catalog Products` KPI (`meta.total`), product counts, View Products, and
  /// assigning products during category create/edit.
  Future<CategoryProductsFetchResult> fetchProductsForCategories({
    int page = 1,
    int limit = 100,
    String search = '',
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = CategoryApiService.sanitizeBranchId(branchId);
    final qp = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search.trim().isNotEmpty) qp['search'] = search.trim();
    if (cleanBranch != null) qp['branch_id'] = cleanBranch;

    final decoded = await api.get(
      '/products',
      queryParams: qp,
      accountEmail: accountEmail,
      branchId: branchId,
    );

    List<dynamic> rawList = const [];
    var total = 0;

    if (decoded is List) {
      rawList = decoded;
      total = rawList.length;
    } else if (decoded is Map) {
      final map = Map<String, dynamic>.from(decoded);
      final data = map['data'];
      if (data is List) {
        rawList = data;
      } else if (data is Map && data['products'] is List) {
        rawList = data['products'] as List;
      }
      final meta = map['meta'] ?? map['pagination'];
      if (meta is Map && meta['total'] != null) {
        total = int.tryParse(meta['total'].toString()) ?? rawList.length;
      } else {
        total = rawList.length;
      }
    }

    final list = rawList
        .whereType<Map>()
        .map((e) => CategoryProductItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return CategoryProductsFetchResult(
      products: list,
      totalCatalogProducts: total,
    );
  }
}

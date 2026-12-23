import '../models/product_models.dart';
import '../services/product_api_service.dart';

class ProductRepository {
  final ProductApiService api;

  ProductRepository({ProductApiService? api})
      : api = api ?? ProductApiService();

  Future<PaginatedProductsResult> fetchProductsPage({
    int page = 1,
    int limit = 50,
    String search = '',
    String category = '',
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = ProductApiService.sanitizeBranchId(branchId);
    final qp = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search.trim().isNotEmpty) qp['search'] = search.trim();
    if (category.trim().isNotEmpty &&
        category.trim().toLowerCase() != 'all categories') {
      qp['category'] = category.trim();
    }
    if (cleanBranch != null) qp['branch_id'] = cleanBranch;

    final decoded = await api.get(
      '/products',
      queryParams: qp,
      accountEmail: accountEmail,
      branchId: branchId,
    );

    if (decoded is List) {
      final list = decoded
          .whereType<Map>()
          .map((e) => ProductModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return PaginatedProductsResult(
        products: list,
        total: list.length,
        page: page,
        limit: limit,
        totalPages: 1,
      );
    }

    if (decoded is Map) {
      final map = Map<String, dynamic>.from(decoded);
      final rawData = map['data'];
      final rawMeta = map['meta'] ?? map['pagination'];
      List<dynamic> rawList = const [];
      if (rawData is List) {
        rawList = rawData;
      } else if (rawData is Map) {
        final inner = rawData['products'] ?? rawData['items'] ?? rawData['rows'];
        if (inner is List) rawList = inner;
      } else if (map['products'] is List) {
        rawList = map['products'] as List;
      }

      final list = rawList
          .whereType<Map>()
          .map((e) => ProductModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      final metaMap = rawMeta is Map
          ? Map<String, dynamic>.from(rawMeta)
          : (rawData is Map
              ? Map<String, dynamic>.from(rawData)
              : <String, dynamic>{});
      final total = _parseInt(
        metaMap['total'] ?? metaMap['totalCount'],
        list.length,
      );
      final resLimit = _parseInt(metaMap['limit'], limit);
      final totalPages = _parseInt(
        metaMap['totalPages'] ?? metaMap['total_pages'],
        total > 0 && resLimit > 0 ? ((total + resLimit - 1) ~/ resLimit) : 1,
      );

      return PaginatedProductsResult(
        products: list,
        total: total,
        page: _parseInt(metaMap['page'], page),
        limit: resLimit,
        totalPages: totalPages < 1 ? 1 : totalPages,
      );
    }

    return PaginatedProductsResult(products: const [], page: page, limit: limit);
  }

  Future<ProductDashboardSummaryModel> fetchDashboardSummary({
    String? accountEmail,
    String? branchId,
  }) async {
    final decoded = await api.get(
      '/products/dashboard-summary',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (decoded is Map) {
      final data = decoded['data'] is Map
          ? Map<String, dynamic>.from(decoded['data'] as Map)
          : Map<String, dynamic>.from(decoded);
      return ProductDashboardSummaryModel.fromJson(data);
    }
    return const ProductDashboardSummaryModel();
  }

  Future<ProductModel> createProduct(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final decoded = await api.post(
      '/products',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (decoded is Map) {
      final data = decoded['data'] is Map
          ? Map<String, dynamic>.from(decoded['data'] as Map)
          : Map<String, dynamic>.from(decoded);
      return ProductModel.fromJson({...payload, ...data});
    }
    return ProductModel.fromJson(payload);
  }

  Future<ProductModel> updateProduct(
    String id,
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final decoded = await api.put(
      '/products/$id',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (decoded is Map) {
      final data = decoded['data'] is Map
          ? Map<String, dynamic>.from(decoded['data'] as Map)
          : Map<String, dynamic>.from(decoded);
      return ProductModel.fromJson({...payload, 'id': id, ...data});
    }
    return ProductModel.fromJson({...payload, 'id': id});
  }

  Future<void> deleteProduct(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    await api.delete(
      '/products/$id',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<ProductImportResultModel> importProductsJson(
    List<Map<String, dynamic>> products, {
    String? accountEmail,
    String? branchId,
  }) async {
    final decoded = await api.post(
      '/products/import',
      body: {'products': products},
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (decoded is Map) {
      return ProductImportResultModel.fromJson(
        Map<String, dynamic>.from(decoded),
      );
    }
    return const ProductImportResultModel();
  }

  Future<String> exportProductsCsv({
    String? accountEmail,
    String? branchId,
  }) {
    return api.getRawText(
      '/products/export',
      queryParams: const {'format': 'csv'},
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<List<HsnSearchResultModel>> searchHsn(
    String query, {
    String? accountEmail,
    String? branchId,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final decoded = await api.get(
      '/hsn/search',
      queryParams: {'q': q},
      accountEmail: accountEmail,
      branchId: branchId,
    );
    List<dynamic> rawList = const [];
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map) {
      final data = decoded['data'];
      if (data is List) rawList = data;
    }
    return rawList
        .whereType<Map>()
        .map((e) => HsnSearchResultModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Read-only dependency for Categories dropdown (uses /products/categories with /categories fallback).
  Future<List<ProductCategoryOption>> fetchCategories({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      dynamic decoded;
      try {
        decoded = await api.get(
          '/products/categories',
          accountEmail: accountEmail,
          branchId: branchId,
        );
      } on ProductApiException catch (e) {
        if (e.statusCode != 404) rethrow;
        decoded = await api.get(
          '/categories',
          accountEmail: accountEmail,
          branchId: branchId,
        );
      }
      List<dynamic> rawList = const [];
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map) {
        final data = decoded['data'];
        if (data is List) {
          rawList = data;
        } else if (data is Map && data['categories'] is List) {
          rawList = data['categories'] as List;
        }
      }
      return rawList
          .whereType<Map>()
          .map((e) => ProductCategoryOption.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Read-only dependency for Warehouses dropdown (gracefully returns empty if 404).
  Future<List<ProductWarehouseOption>> fetchWarehouses({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final decoded = await api.get(
        '/warehouses',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      List<dynamic> rawList = const [];
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map) {
        final data = decoded['data'];
        if (data is List) {
          rawList = data;
        } else if (data is Map && data['warehouses'] is List) {
          rawList = data['warehouses'] as List;
        }
      }
      return rawList
          .whereType<Map>()
          .map((e) => ProductWarehouseOption.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static int _parseInt(dynamic v, int fallback) {
    if (v == null) return fallback;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? fallback;
  }
}

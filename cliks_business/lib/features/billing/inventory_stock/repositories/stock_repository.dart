import '../models/stock_models.dart';
import '../services/stock_api_service.dart';

class StockProductsLookupResult {
  final Map<String, StockProductMeta> byId;
  final int totalCatalogProducts;

  const StockProductsLookupResult({
    this.byId = const {},
    this.totalCatalogProducts = 0,
  });
}

class StockRepository {
  final StockApiService api;

  StockRepository({StockApiService? api}) : api = api ?? StockApiService();

  Future<List<StockRecordModel>> fetchStocks({
    String? warehouseId,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = StockApiService.sanitizeBranchId(branchId);
    final qp = <String, String>{'page': '1', 'limit': '200'};
    if (cleanBranch != null) qp['branch_id'] = cleanBranch;
    if (warehouseId != null && warehouseId.trim().isNotEmpty) {
      qp['warehouse_id'] = warehouseId.trim();
    }

    final decoded = await api.get(
      '/stock',
      queryParams: qp.isEmpty ? null : qp,
      accountEmail: accountEmail,
      branchId: branchId,
    );

    final rawList = _extractList(decoded, const [
      'stock',
      'stocks',
      'items',
      'records',
      'rows',
    ]);

    return rawList
        .whereType<Map>()
        .map((e) => StockRecordModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Calls `PATCH /stock/:stock_id/adjust-quantity` with `{"delta": <signed int>}`.
  Future<Map<String, dynamic>> adjustStock({
    required String stockId,
    required String productId,
    required String warehouseId,
    required String adjustmentType,
    required int quantity,
    required String reason,
    String? auditedBy,
    String? notes,
    String? accountEmail,
    String? branchId,
  }) async {
    final targetId =
        stockId.trim().isNotEmpty ? stockId.trim() : productId.trim();
    final signedDelta = adjustmentType == 'decrease' ? -quantity : quantity;
    final payload = <String, dynamic>{
      'delta': signedDelta,
      if (reason.trim().isNotEmpty) 'reason': reason.trim(),
      if (auditedBy != null && auditedBy.trim().isNotEmpty)
        'audited_by': auditedBy.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    final decoded = await api.patch(
      '/stock/$targetId/adjust-quantity',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (decoded is Map && decoded['data'] is Map) {
      return Map<String, dynamic>.from(decoded['data'] as Map);
    }
    return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
  }

  Future<void> transferStock({
    required String productId,
    required String fromWarehouseId,
    required String toWarehouseId,
    required int quantity,
    String? notes,
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = <String, dynamic>{
      'product_id': int.tryParse(productId) ?? productId,
      'from_warehouse_id': int.tryParse(fromWarehouseId) ?? fromWarehouseId,
      'to_warehouse_id': int.tryParse(toWarehouseId) ?? toWarehouseId,
      'quantity': quantity,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    await api.post(
      '/warehouses/transfer',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<List<StockMovementModel>> fetchStockHistory({
    String? productId,
    String? warehouseId,
    String? accountEmail,
    String? branchId,
  }) async {
    final qp = <String, String>{};
    if (productId != null && productId.trim().isNotEmpty) {
      qp['product_id'] = productId.trim();
    }
    if (warehouseId != null && warehouseId.trim().isNotEmpty) {
      qp['warehouse_id'] = warehouseId.trim();
    }

    final decoded = await api.get(
      '/stock/history',
      queryParams: qp.isEmpty ? null : qp,
      accountEmail: accountEmail,
      branchId: branchId,
    );

    final rawList = _extractList(decoded, const [
      'history',
      'movements',
      'logs',
      'items',
      'records',
      'rows',
    ]);

    return rawList
        .whereType<Map>()
        .map((e) => StockMovementModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Calls `GET /stock/:id` (with 404 fallback to `GET /stock/product/:productId`).
  Future<StockRecordModel?> fetchStockDetail({
    required String stockId,
    required String productId,
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      dynamic decoded;
      try {
        decoded = await api.get(
          '/stock/$stockId',
          accountEmail: accountEmail,
          branchId: branchId,
        );
      } on StockApiException catch (e) {
        if (!e.isNotFound || productId.isEmpty) rethrow;
        decoded = await api.get(
          '/stock/product/$productId',
          accountEmail: accountEmail,
          branchId: branchId,
        );
      }
      if (decoded is Map) {
        final data = decoded['data'];
        if (data is Map) {
          return StockRecordModel.fromJson(Map<String, dynamic>.from(data));
        }
        if (decoded.containsKey('product_id') || decoded.containsKey('id')) {
          return StockRecordModel.fromJson(Map<String, dynamic>.from(decoded));
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Calls `GET /stock/:id/history` (with 404 fallback to `GET /stock/history?product_id=...`).
  Future<List<StockMovementModel>> fetchStockItemHistory({
    required String stockId,
    required String productId,
    String? warehouseId,
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final decoded = await api.get(
        '/stock/$stockId/history',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      final rawList = _extractList(decoded, const [
        'history',
        'movements',
        'logs',
        'items',
        'records',
        'rows',
      ]);
      if (rawList.isNotEmpty) {
        return rawList
            .whereType<Map>()
            .map((e) => StockMovementModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } on StockApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
    return fetchStockHistory(
      productId: productId,
      warehouseId: warehouseId,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  /// Calls `POST /stock/inward` (with 404 fallback to `POST /stock/:id/inward`).
  Future<Map<String, dynamic>> recordStockInward({
    required String stockId,
    required String productId,
    required String warehouseId,
    required String purchaseDate,
    required String referenceNumber,
    required String supplierName,
    required String receivedBy,
    required int quantity,
    double? unitRate,
    String? notes,
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = <String, dynamic>{
      'stock_id': int.tryParse(stockId) ?? stockId,
      'product_id': int.tryParse(productId) ?? productId,
      'warehouse_id': int.tryParse(warehouseId) ?? warehouseId,
      'purchase_date': purchaseDate,
      'reference_number': referenceNumber,
      'po_number': referenceNumber,
      'supplier_name': supplierName,
      'vendor_name': supplierName,
      'received_by': receivedBy,
      'handled_by': receivedBy,
      'quantity': quantity,
      'unit_rate': ?unitRate,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    try {
      final decoded = await api.post(
        '/stock/inward',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      if (decoded is Map && decoded['data'] is Map) {
        return Map<String, dynamic>.from(decoded['data'] as Map);
      }
      return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
    } on StockApiException catch (e) {
      if (!e.isNotFound) rethrow;
      final decoded = await api.post(
        '/stock/$stockId/inward',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      if (decoded is Map && decoded['data'] is Map) {
        return Map<String, dynamic>.from(decoded['data'] as Map);
      }
      return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
    }
  }

  /// Read-only dependency: `GET /warehouses`
  Future<List<StockWarehouseOption>> fetchWarehouses({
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
          .map((e) => StockWarehouseOption.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Read-only dependency: `GET /products` for unit, cost, unlimited flag & `meta.total`
  Future<StockProductsLookupResult> fetchProductsLookup({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final cleanBranch = StockApiService.sanitizeBranchId(branchId);
      final qp = <String, String>{'page': '1', 'limit': '200'};
      if (cleanBranch != null) qp['branch_id'] = cleanBranch;

      final decoded = await api.get(
        '/products',
        queryParams: qp,
        accountEmail: accountEmail,
        branchId: branchId,
      );

      final rawList = _extractList(decoded, const [
        'products',
        'items',
        'records',
        'rows',
      ]);
      var total = rawList.length;
      if (decoded is Map) {
        final data = decoded['data'];
        final meta = decoded['meta'] ?? decoded['pagination'];
        if (data is Map && data['total'] != null) {
          total = int.tryParse(data['total'].toString()) ?? rawList.length;
        } else if (meta is Map && meta['total'] != null) {
          total = int.tryParse(meta['total'].toString()) ?? rawList.length;
        }
      }

      final byId = <String, StockProductMeta>{};
      for (final item in rawList.whereType<Map>()) {
        final m = StockProductMeta.fromJson(Map<String, dynamic>.from(item));
        if (m.id.isNotEmpty) byId[m.id] = m;
      }
      return StockProductsLookupResult(byId: byId, totalCatalogProducts: total);
    } catch (_) {
      return const StockProductsLookupResult();
    }
  }

  /// Fetches `GET /pos/orders?limit=500` and `GET /billing/invoices?limit=200`
  /// for Product Detail & Daily Selling History.
  Future<List<Map<String, dynamic>>> fetchCompletedInvoices({
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = StockApiService.sanitizeBranchId(branchId);

    Future<List<Map<String, dynamic>>> fetchFrom(
      String path,
      String limit,
    ) async {
      try {
        final qp = <String, String>{'limit': limit};
        if (cleanBranch != null) qp['branch_id'] = cleanBranch;
        final decoded = await api.get(
          path,
          queryParams: qp,
          accountEmail: accountEmail,
          branchId: branchId,
        );
        final rawList = _extractList(decoded, const [
          'orders',
          'invoices',
          'items',
          'records',
          'rows',
        ]);
        return rawList
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((inv) {
              final st = (inv['status'] ?? '').toString().toLowerCase();
              return !st.contains('cancel') && !st.contains('draft');
            })
            .toList();
      } catch (_) {
        return const [];
      }
    }

    final results = await Future.wait([
      fetchFrom('/pos/orders', '500'),
      fetchFrom('/billing/invoices', '200'),
    ]);

    final merged = <String, Map<String, dynamic>>{};
    for (final list in results) {
      for (final inv in list) {
        final key = (inv['invoice_number'] ?? inv['id'] ?? '').toString();
        if (key.isEmpty) continue;
        merged.putIfAbsent(key, () => inv);
      }
    }
    return merged.values.toList();
  }

  static List<dynamic> _extractList(dynamic decoded, List<String> nestedKeys) {
    if (decoded is List) return decoded;
    if (decoded is Map) {
      final data = decoded['data'];
      if (data is List) return data;
      if (data is Map) {
        for (final key in nestedKeys) {
          if (data[key] is List) return data[key] as List;
        }
      }
      for (final key in nestedKeys) {
        if (decoded[key] is List) return decoded[key] as List;
      }
    }
    return const [];
  }
}

import '../models/warehouse_models.dart';
import '../services/warehouse_api_service.dart';

class WarehouseRepository {
  final WarehouseApiService api;

  WarehouseRepository({WarehouseApiService? api})
      : api = api ?? WarehouseApiService();

  /// `GET /warehouses`
  Future<List<WarehouseFacilityModel>> fetchWarehouses({
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = WarehouseApiService.sanitizeBranchId(branchId);
    final qp = cleanBranch != null ? {'branch_id': cleanBranch} : null;

    final decoded = await api.get(
      '/warehouses',
      queryParams: qp,
      accountEmail: accountEmail,
      branchId: branchId,
    );

    final rawList = _extractList(decoded, const [
      'warehouses',
      'facilities',
      'items',
      'records',
      'rows',
    ]);
    return rawList
        .whereType<Map>()
        .map((e) => WarehouseFacilityModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// `POST /warehouses`
  Future<WarehouseFacilityModel> createWarehouse({
    required String name,
    required String code,
    required String location,
    required int capacity,
    bool isActive = true,
    String? facilityType,
    String? address,
    String? pincode,
    String? city,
    String? state,
    String? contactPerson,
    String? phone,
    String? email,
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'code': code.trim(),
      'location': location.trim(),
      'capacity': capacity,
      'is_active': isActive,
      if (facilityType != null && facilityType.trim().isNotEmpty)
        'facility_type': facilityType.trim(),
      if (address != null && address.trim().isNotEmpty) 'address': address.trim(),
      if (pincode != null && pincode.trim().isNotEmpty) 'pincode': pincode.trim(),
      if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      if (state != null && state.trim().isNotEmpty) 'state': state.trim(),
      if (contactPerson != null && contactPerson.trim().isNotEmpty)
        'contact_person': contactPerson.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
    };

    final decoded = await api.post(
      '/warehouses',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );

    final data = decoded is Map && decoded['data'] is Map
        ? Map<String, dynamic>.from(decoded['data'] as Map)
        : (decoded is Map ? Map<String, dynamic>.from(decoded) : payload);
    return WarehouseFacilityModel.fromJson(data);
  }

  /// `PUT /warehouses/:id`
  Future<WarehouseFacilityModel> updateWarehouse({
    required String warehouseId,
    required String name,
    required String code,
    required String location,
    required int capacity,
    required bool isActive,
    String? facilityType,
    String? address,
    String? pincode,
    String? city,
    String? state,
    String? contactPerson,
    String? phone,
    String? email,
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'code': code.trim(),
      'location': location.trim(),
      'capacity': capacity,
      'is_active': isActive,
      if (facilityType != null && facilityType.trim().isNotEmpty)
        'facility_type': facilityType.trim(),
      if (address != null && address.trim().isNotEmpty) 'address': address.trim(),
      if (pincode != null && pincode.trim().isNotEmpty) 'pincode': pincode.trim(),
      if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      if (state != null && state.trim().isNotEmpty) 'state': state.trim(),
      if (contactPerson != null && contactPerson.trim().isNotEmpty)
        'contact_person': contactPerson.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
    };

    final decoded = await api.put(
      '/warehouses/$warehouseId',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );

    final data = decoded is Map && decoded['data'] is Map
        ? Map<String, dynamic>.from(decoded['data'] as Map)
        : (decoded is Map ? Map<String, dynamic>.from(decoded) : payload);
    return WarehouseFacilityModel.fromJson(data);
  }

  /// `DELETE /warehouses/:id`
  Future<void> deleteWarehouse({
    required String warehouseId,
    String? accountEmail,
    String? branchId,
  }) async {
    await api.delete(
      '/warehouses/$warehouseId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  /// Read-only dependency: `GET /stock` (live backend singular route)
  Future<List<WarehouseStockRowModel>> fetchWarehouseStock({
    String? warehouseId,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = WarehouseApiService.sanitizeBranchId(branchId);
    final qp = <String, String>{};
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
        .map(
          (e) => WarehouseStockRowModel.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();
  }

  /// Fetches products/stock rows belonging to a specific warehouse (`View the List` modal).
  /// Calls `GET /warehouses/:id/products`, falling back to `GET /warehouses/:id/stock`
  /// and `GET /stock?warehouse_id=:id` when empty/404.
  Future<List<WarehouseStockRowModel>> fetchProductsForWarehouse({
    required String warehouseId,
    required String warehouseName,
    String? accountEmail,
    String? branchId,
  }) async {
    Future<List<WarehouseStockRowModel>> tryRoute(
      String path, [
      Map<String, String>? qp,
    ]) async {
      final decoded = await api.get(
        path,
        queryParams: qp,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      final rawList = _extractList(decoded, const [
        'products',
        'stock',
        'stocks',
        'items',
        'records',
        'rows',
      ]);
      return rawList.whereType<Map>().map((raw) {
        final m = Map<String, dynamic>.from(raw);
        m['warehouse_id'] ??= warehouseId;
        m['warehouse_name'] ??= warehouseName;
        // Handle product-shaped payloads returned by /warehouses/:id/products
        m['product_id'] ??= m['id'] ?? m['_id'];
        m['product_name'] ??= m['name'];
        return WarehouseStockRowModel.fromJson(m);
      }).toList();
    }

    try {
      final byProducts = await tryRoute('/warehouses/$warehouseId/products');
      if (byProducts.isNotEmpty) return byProducts;
    } on WarehouseApiException catch (e) {
      if (!e.isNotFound && e.statusCode != 400) rethrow;
    }

    try {
      final byWarehouseStock = await tryRoute('/warehouses/$warehouseId/stock');
      if (byWarehouseStock.isNotEmpty) return byWarehouseStock;
    } on WarehouseApiException catch (e) {
      if (!e.isNotFound && e.statusCode != 400) rethrow;
    }

    return fetchWarehouseStock(
      warehouseId: warehouseId,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  /// `GET /warehouses/transfers` (falls back to `GET /warehouses/transfer` on 404)
  Future<List<WarehouseTransferModel>> fetchWarehouseTransfers({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      dynamic decoded;
      try {
        decoded = await api.get(
          '/warehouses/transfers',
          accountEmail: accountEmail,
          branchId: branchId,
        );
      } on WarehouseApiException catch (e) {
        if (!e.isNotFound) rethrow;
        decoded = await api.get(
          '/warehouses/transfer',
          accountEmail: accountEmail,
          branchId: branchId,
        );
      }
      final rawList = _extractList(decoded, const [
        'transfers',
        'shipments',
        'items',
        'records',
        'rows',
      ]);
      return rawList
          .whereType<Map>()
          .map(
            (e) => WarehouseTransferModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } on WarehouseApiException catch (e) {
      if (e.isNotFound) return const [];
      rethrow;
    }
  }

  /// `GET /warehouses/inward` (falls back to `GET /warehouses/receipts` on 404)
  Future<List<GoodsInwardReceiptModel>> fetchGoodsInwardLogs({
    String? warehouseId,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = WarehouseApiService.sanitizeBranchId(branchId);
    final qp = <String, String>{};
    if (cleanBranch != null) qp['branch_id'] = cleanBranch;
    if (warehouseId != null && warehouseId.trim().isNotEmpty) {
      qp['warehouse_id'] = warehouseId.trim();
    }

    dynamic decoded;
    try {
      decoded = await api.get(
        '/warehouses/inward',
        queryParams: qp.isEmpty ? null : qp,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on WarehouseApiException catch (e) {
      if (!e.isNotFound) rethrow;
      decoded = await api.get(
        '/warehouses/receipts',
        queryParams: qp.isEmpty ? null : qp,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }

    final rawList = _extractList(decoded, const [
      'inward',
      'receipts',
      'logs',
      'items',
      'records',
      'rows',
    ]);
    return rawList
        .whereType<Map>()
        .map(
          (e) => GoodsInwardReceiptModel.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();
  }

  /// Submits Goods Inward Receipt:
  /// - When tied to a purchase order (`purchaseId` non-empty): invokes
  ///   `POST /purchases/:id/receive-goods` (NEVER double-calling `/stock`).
  /// - Otherwise: invokes `POST /warehouses/inward` (or `POST /stock/inward` on 404).
  Future<Map<String, dynamic>> logGoodsInwardReceipt({
    String? purchaseId,
    required String purchaseBillRef,
    required String productId,
    required String warehouseId,
    required int quantity,
    required String receivedBy,
    String? notes,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanPo = (purchaseId ?? '').trim();
    if (cleanPo.isNotEmpty) {
      final decoded = await api.post(
        '/purchases/$cleanPo/receive-goods',
        body: {
          'warehouse_id': int.tryParse(warehouseId) ?? warehouseId,
          'received_by': receivedBy.trim(),
          'purchase_bill_ref': purchaseBillRef.trim(),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          'items': [
            {
              'product_id': int.tryParse(productId) ?? productId,
              'received_quantity': quantity,
              'quantity': quantity,
              'warehouse_id': int.tryParse(warehouseId) ?? warehouseId,
            },
          ],
        },
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
    }

    final payload = <String, dynamic>{
      'purchase_bill_ref': purchaseBillRef.trim(),
      'reference_number': purchaseBillRef.trim(),
      'product_id': int.tryParse(productId) ?? productId,
      'warehouse_id': int.tryParse(warehouseId) ?? warehouseId,
      'destination_warehouse_id': int.tryParse(warehouseId) ?? warehouseId,
      'quantity': quantity,
      'received_qty': quantity,
      'received_by': receivedBy.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    try {
      final decoded = await api.post(
        '/warehouses/inward',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
    } on WarehouseApiException catch (e) {
      if (!e.isNotFound) rethrow;
      final decoded = await api.post(
        '/stock/inward',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
    }
  }

  /// Read-only dependency: `GET /purchases` for Goods Inward modal dropdown
  Future<List<PurchaseOrderLookupModel>> fetchPurchasesLookup({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final cleanBranch = WarehouseApiService.sanitizeBranchId(branchId);
      final qp = <String, String>{'page': '1', 'limit': '100'};
      if (cleanBranch != null) qp['branch_id'] = cleanBranch;

      final decoded = await api.get(
        '/purchases',
        queryParams: qp,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      final rawList = _extractList(decoded, const [
        'purchases',
        'orders',
        'items',
        'records',
        'rows',
      ]);
      return rawList
          .whereType<Map>()
          .map(
            (e) =>
                PurchaseOrderLookupModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Read-only dependency: `GET /products` for costing, units & product lookup
  Future<Map<String, WarehouseProductLookupModel>> fetchProductsLookup({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final cleanBranch = WarehouseApiService.sanitizeBranchId(branchId);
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
      final map = <String, WarehouseProductLookupModel>{};
      for (final raw in rawList.whereType<Map>()) {
        final p = WarehouseProductLookupModel.fromJson(
          Map<String, dynamic>.from(raw),
        );
        if (p.id.isNotEmpty) map[p.id] = p;
      }
      return map;
    } catch (_) {
      return const {};
    }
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

import '../models/purchase_models.dart';
import '../services/purchase_api_service.dart';

/// Repository mapping all 22 documented Purchase endpoints.
class PurchaseRepository {
  final PurchaseApiService _api;

  PurchaseRepository({PurchaseApiService? apiService})
      : _api = apiService ?? PurchaseApiService();

  // A. Purchase CRUD
  Future<List<PurchaseOrderModel>> getPurchases({
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
  }) async {
    final data = await _api.get(
      '/purchases',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParameters: queryParameters,
    );
    final results = <PurchaseOrderModel>[];
    final seenIds = <String>{};

    void addItems(List<Map<String, dynamic>> rawList, {bool forceIncoming = false}) {
      for (final item in rawList) {
        final model = PurchaseOrderModel.fromJson(
          item,
          forceIncoming: forceIncoming,
          currentAccountEmail: accountEmail,
        );
        final key = '${model.id}_${model.purchaseNumber}_${model.isIncoming}';
        if (seenIds.add(key)) {
          results.add(model);
        }
      }
    }

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      const incomingKeys = [
        'incomingOrders',
        'incoming_orders',
        'incoming',
        'receivedOrders',
        'received_orders',
        'buyerOrders',
        'buyer_orders',
      ];
      for (final key in incomingKeys) {
        if (map[key] is List) {
          addItems(
            extractPurchaseJsonList(map[key]),
            forceIncoming: true,
          );
        }
      }
    }

    addItems(
      extractPurchaseJsonList(
        data,
        const ['purchases', 'orders', 'bills', 'items', 'records', 'rows'],
      ),
    );
    return results;
  }

  Future<PurchaseOrderModel> createPurchase({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/purchases',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return PurchaseOrderModel.fromJson(data);
    }
    return PurchaseOrderModel.fromJson(payload);
  }

  Future<PurchaseOrderModel> updatePurchase({
    required String purchaseId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.put(
      '/purchases/$purchaseId',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return PurchaseOrderModel.fromJson(data);
    }
    return PurchaseOrderModel.fromJson(payload);
  }

  Future<void> deletePurchase({
    required String purchaseId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/purchases/$purchaseId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // B. Payments and Inventory Operations
  Future<dynamic> recordPayment({
    required String purchaseId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/purchases/$purchaseId/payments',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<dynamic> receiveGoods({
    required String purchaseId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/purchases/$purchaseId/receive-goods',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<dynamic> updateStockFromPurchase({
    required String purchaseId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/purchases/$purchaseId/stock-update',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<dynamic> fulfillInternalRequisition({
    required String purchaseId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/purchases/$purchaseId/fulfill-internal-requisition',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // C. Buyer and Supplier Operations
  Future<dynamic> supplierConfirm({
    required String purchaseId,
    Map<String, dynamic>? payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/purchases/$purchaseId/supplier-confirm',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<dynamic> buyerResponse({
    required String purchaseId,
    required String action,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/purchases/$purchaseId/buyer-response',
      body: {'action': action},
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<dynamic> sendWhatsapp({
    required String purchaseId,
    Map<String, dynamic>? payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/purchases/$purchaseId/send-whatsapp',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // D. Import & Export
  Future<dynamic> importPurchases({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/purchases/import',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<String> exportPurchases({
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
  }) async {
    final data = await _api.get(
      '/purchases/export',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParameters: queryParameters,
      allowRawText: true,
    );
    return data?.toString() ?? '';
  }

  // E. Product & Stock Dependencies
  Future<List<PurchaseProductModel>> getProducts({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/products',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractPurchaseJsonList(
      data,
      const ['products', 'items', 'records', 'rows'],
    ).map(PurchaseProductModel.fromJson).toList();
  }

  Future<List<PurchaseStockItemModel>> getStock({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/stock',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractPurchaseJsonList(
      data,
      const ['stock', 'items', 'records', 'rows'],
    ).map(PurchaseStockItemModel.fromJson).toList();
  }

  // F. Supplier Dependencies & Chat
  Future<List<PurchaseSupplierModel>> getSuppliers({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/suppliers',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractPurchaseJsonList(
      data,
      const ['suppliers', 'items', 'records', 'rows'],
    ).map((j) => PurchaseSupplierModel.fromJson(j)).toList();
  }

  Future<List<PurchaseSupplierModel>> getNetworkSuppliers({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/suppliers/network',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractPurchaseJsonList(
      data,
      const ['suppliers', 'network', 'items', 'records', 'rows'],
    ).map((j) => PurchaseSupplierModel.fromJson(j, isNetwork: true)).toList();
  }

  Future<List<PurchaseChatMessageModel>> getSupplierChats({
    required String supplierId,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/suppliers/$supplierId/chats',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractPurchaseJsonList(
      data,
      const ['messages', 'chats', 'items', 'records', 'rows'],
    ).map(PurchaseChatMessageModel.fromJson).toList();
  }

  Future<PurchaseChatMessageModel> sendSupplierChat({
    required String supplierId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/suppliers/$supplierId/chats',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return PurchaseChatMessageModel.fromJson(data);
    }
    return PurchaseChatMessageModel.fromJson(payload);
  }

  // G. Returns, Warehouses, Settings
  Future<List<PurchaseReturnModel>> getReturns({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/returns',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final rawList = extractPurchaseJsonList(
      data,
      const [
        'purchaseReturns',
        'purchase_returns',
        'supplierReturns',
        'supplier_returns',
        'returns',
        'creditNotes',
        'credit_notes',
        'debitNotes',
        'debit_notes',
        'items',
        'records',
        'rows',
        'data',
      ],
    );
    return rawList.where((j) {
      final t = (j['return_type'] ?? j['type'] ?? j['module'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      // Exclude explicit sales returns if /returns mixes sales & purchase returns.
      return !t.contains('sale') && !t.contains('customer');
    }).map(PurchaseReturnModel.fromJson).toList();
  }

  Future<List<PurchaseWarehouseModel>> getWarehouses({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/warehouses',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractPurchaseJsonList(
      data,
      const ['warehouses', 'items', 'records', 'rows'],
    ).map(PurchaseWarehouseModel.fromJson).toList();
  }

  Future<PurchaseSettingsModel> getSettings({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/settings',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return PurchaseSettingsModel.fromJson(data);
    }
    return const PurchaseSettingsModel();
  }
}

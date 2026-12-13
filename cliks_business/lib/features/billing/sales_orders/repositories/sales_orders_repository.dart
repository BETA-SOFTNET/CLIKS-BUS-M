import '../models/sales_order_models.dart';
import '../services/sales_orders_api_service.dart';

/// Repository covering the 5 documented Sales Order APIs and read-only
/// customer & product lookups (`GET /crm/customers`, `GET /products`, `GET /inventory`).
class SalesOrdersRepository {
  final SalesOrdersApiService _api;

  SalesOrdersRepository({SalesOrdersApiService? api})
      : _api = api ?? SalesOrdersApiService();

  /// `GET /orders` with optional `branch_id`, `status`, and `search` filters.
  Future<List<SalesOrderModel>> fetchOrders({
    String? accountEmail,
    String? branchId,
    String? status,
    String? search,
  }) async {
    final cleanBranch = SalesOrdersApiService.sanitizeBranchId(branchId);
    final query = <String, String>{};
    if (cleanBranch != null) query['branch_id'] = cleanBranch;
    if (status != null && status.trim().isNotEmpty && status.toLowerCase() != 'all') {
      query['status'] = status.trim().toLowerCase();
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final data = await _api.get(
      '/orders',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParams: query.isEmpty ? null : query,
    );
    final list = extractSalesOrderJsonList(data);
    return list.map(SalesOrderModel.fromJson).toList();
  }

  /// `POST /orders`
  Future<SalesOrderModel> createOrder({
    required SalesOrderModel order,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = SalesOrdersApiService.sanitizeBranchId(branchId);
    final payload = order.toApiPayload(activeBranchId: cleanBranch);
    final data = await _api.post(
      '/orders',
      accountEmail: accountEmail,
      branchId: branchId,
      body: payload,
    );
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final nested = map['order'];
      if (nested is Map) {
        return SalesOrderModel.fromJson(Map<String, dynamic>.from(nested));
      }
      if (map.containsKey('id') || map.containsKey('order_number')) {
        return SalesOrderModel.fromJson(map);
      }
    }
    return order;
  }

  /// `PUT /orders/:id`
  Future<SalesOrderModel> updateOrder({
    required SalesOrderModel order,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = SalesOrdersApiService.sanitizeBranchId(branchId);
    final payload = order.toApiPayload(activeBranchId: cleanBranch);
    final data = await _api.put(
      '/orders/${order.id}',
      accountEmail: accountEmail,
      branchId: branchId,
      body: payload,
    );
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final nested = map['order'];
      if (nested is Map) {
        return SalesOrderModel.fromJson(Map<String, dynamic>.from(nested));
      }
      if (map.containsKey('id') || map.containsKey('order_number')) {
        return SalesOrderModel.fromJson(map);
      }
    }
    return order;
  }

  /// `DELETE /orders/:id`
  Future<void> deleteOrder({
    required String orderId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/orders/$orderId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  /// `POST /orders/:id/convert-to-invoice`
  Future<SalesOrderConversionResult> convertOrderToInvoice({
    required String orderId,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/orders/$orderId/convert-to-invoice',
      accountEmail: accountEmail,
      branchId: branchId,
      body: const {},
    );
    if (data is Map) {
      return SalesOrderConversionResult.fromJson(
        Map<String, dynamic>.from(data),
        fallbackOrderId: orderId,
      );
    }
    return SalesOrderConversionResult(
      orderId: orderId,
      invoiceId: '',
      invoiceNumber: '',
      status: 'converted',
      message: 'Sales order converted to invoice.',
    );
  }

  /// Read-only customer dropdown source: `GET /crm/customers`
  Future<List<SalesOrderCustomerModel>> fetchCustomers({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/crm/customers',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractSalesOrderJsonList(data)
        .map(SalesOrderCustomerModel.fromJson)
        .toList();
  }

  /// Read-only product dropdown source: `GET /products` (with `GET /inventory` fallback on 404).
  Future<List<SalesOrderProductModel>> fetchProducts({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _api.get(
        '/products',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractSalesOrderJsonList(data)
          .map(SalesOrderProductModel.fromJson)
          .toList();
    } on SalesOrdersApiException catch (e) {
      if (!e.isNotFound) rethrow;
      final invData = await _api.get(
        '/inventory',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractSalesOrderJsonList(invData)
          .map(SalesOrderProductModel.fromJson)
          .toList();
    }
  }
}

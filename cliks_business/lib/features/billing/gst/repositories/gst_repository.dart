import '../models/gst_models.dart';
import '../services/gst_api_service.dart';

/// Repository mapping all 16 documented Books -> Finance -> Tax (GST) endpoints.
class GstRepository {
  final GstApiService _api;

  GstRepository({GstApiService? apiService}) : _api = apiService ?? GstApiService();

  // A. GST Invoices
  Future<List<GstInvoiceModel>> getGstInvoices({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/gst/invoices',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractGstJsonList(
      data,
      const ['invoices', 'items', 'records', 'rows'],
    ).map(GstInvoiceModel.fromJson).toList();
  }

  Future<GstInvoiceModel> createGstInvoice({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/gst/invoices',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return GstInvoiceModel.fromJson(data);
    }
    return GstInvoiceModel.fromJson(payload);
  }

  Future<void> deleteGstInvoice({
    required String invoiceId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/gst/invoices/$invoiceId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // B. GST Reconciliation
  Future<List<GstReconciliationModel>> getReconciliations({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/gst/reconciliations',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractGstJsonList(
      data,
      const ['reconciliations', 'items', 'records', 'rows'],
    ).map(GstReconciliationModel.fromJson).toList();
  }

  Future<dynamic> runReconciliation({
    Map<String, dynamic>? payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/gst/reconciliations',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // C. GSTR-3B
  Future<Gstr3bSummaryModel> getGstr3b({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/gst/gstr3b',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return Gstr3bSummaryModel.fromJson(data);
    }
    return const Gstr3bSummaryModel();
  }

  // D. GSTR-9
  Future<Gstr9SummaryModel> getGstr9({
    required String fy,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/gst/gstr9',
      queryParameters: {'fy': fy},
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return Gstr9SummaryModel.fromJson(data, fy);
    }
    return Gstr9SummaryModel(financialYear: fy);
  }

  // E. E-Way Bills
  Future<List<GstEwayBillModel>> getEwayBills({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/gst/eways',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractGstJsonList(
      data,
      const ['eways', 'ewayBills', 'items', 'records', 'rows'],
    ).map(GstEwayBillModel.fromJson).toList();
  }

  Future<GstEwayBillModel> generateEwayBill({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/compliance/eway-bill',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return GstEwayBillModel.fromJson(data);
    }
    return GstEwayBillModel.fromJson(payload);
  }

  // F. GST Settings
  Future<GstSettingsModel> getGstSettings({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/gst/settings',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return GstSettingsModel.fromJson(data);
    }
    return const GstSettingsModel();
  }

  // G. Business Profile
  Future<GstBusinessProfileModel> getBusinessProfile({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/profile',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return GstBusinessProfileModel.fromJson(data);
    }
    return const GstBusinessProfileModel();
  }

  // H. Billing Invoices (supporting sales reference)
  Future<List<GstInvoiceModel>> getBillingInvoices({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/billing/invoices',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractGstJsonList(
      data,
      const ['invoices', 'items', 'records', 'rows'],
    ).map(GstInvoiceModel.fromJson).toList();
  }

  // I. Inventory (HSN / tax)
  Future<List<GstProductModel>> getInventory({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/inventory',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractGstJsonList(
      data,
      const ['items', 'products', 'inventory', 'records', 'rows'],
    ).map(GstProductModel.fromJson).toList();
  }

  // J. Customers
  Future<List<GstCustomerModel>> getCustomers({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/crm/customers',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractGstJsonList(
      data,
      const ['customers', 'items', 'records', 'rows'],
    ).map(GstCustomerModel.fromJson).toList();
  }

  Future<GstCustomerModel> quickAddCustomer({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/crm/customers',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return GstCustomerModel.fromJson(data);
    }
    return GstCustomerModel.fromJson(payload);
  }

  // K. Suppliers
  Future<List<GstSupplierModel>> getSuppliers({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/suppliers',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractGstJsonList(
      data,
      const ['suppliers', 'items', 'records', 'rows'],
    ).map(GstSupplierModel.fromJson).toList();
  }
}

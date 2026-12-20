import '../models/supplier_models.dart';
import '../services/supplier_api_service.dart';

/// Repository mapping all 14 documented Supplier endpoints (plus read-only
/// purchase lookup for aging & procurement share calculation).
class SupplierRepository {
  final SupplierApiService _api;

  SupplierRepository({SupplierApiService? apiService})
      : _api = apiService ?? SupplierApiService();

  // A. Supplier CRUD
  Future<List<SupplierRecord>> getSuppliers({
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
  }) async {
    final data = await _api.get(
      '/suppliers',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParameters: queryParameters,
    );
    return extractSupplierJsonList(
      data,
      const ['suppliers', 'items', 'records', 'rows'],
    ).map(SupplierRecord.fromJson).where((s) => !s.isDeleted).toList();
  }

  Future<SupplierRecord> createSupplier({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/suppliers',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return SupplierRecord.fromJson(data);
    }
    return SupplierRecord.fromJson(payload);
  }

  Future<SupplierRecord> updateSupplier({
    required String supplierId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.put(
      '/suppliers/$supplierId',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return SupplierRecord.fromJson(data);
    }
    return SupplierRecord.fromJson({...payload, 'id': supplierId});
  }

  Future<void> deleteSupplier({
    required String supplierId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/suppliers/$supplierId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // B. Supplier Ledger & Payments
  Future<SupplierLedgerResponse> getSupplierLedger({
    required String supplierId,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/suppliers/$supplierId/ledger',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final entries = extractSupplierJsonList(
      data,
      const ['ledger', 'entries', 'transactions', 'items', 'records', 'rows'],
    ).map(SupplierLedgerEntryModel.fromJson).toList();

    var opening = 0.0;
    var closing = entries.isNotEmpty ? entries.last.runningBalance : 0.0;
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final ob = map['opening_balance'] ?? map['openingBalance'];
      final cb = map['closing_balance'] ?? map['closingBalance'] ?? map['running_balance'];
      if (ob is num) opening = ob.toDouble();
      if (cb is num) closing = cb.toDouble();
    }

    return SupplierLedgerResponse(
      supplierId: supplierId,
      openingBalance: opening,
      closingBalance: closing,
      entries: entries,
    );
  }

  Future<dynamic> recordSupplierPayment({
    required String supplierId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/suppliers/$supplierId/payments',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // C. Import & Export
  Future<SupplierImportResult> importSuppliers({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/suppliers/import',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return SupplierImportResult.fromJson(data);
  }

  Future<String> exportSuppliers({
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
  }) async {
    final data = await _api.get(
      '/suppliers/export',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParameters: queryParameters,
      allowRawText: true,
    );
    return data?.toString() ?? '';
  }

  // D. Supplier Communication
  Future<List<SupplierChatMessageModel>> getSupplierChats({
    required String supplierId,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/suppliers/$supplierId/chats',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractSupplierJsonList(
      data,
      const ['messages', 'chats', 'items', 'records', 'rows'],
    ).map(SupplierChatMessageModel.fromJson).toList();
  }

  Future<SupplierChatMessageModel> sendSupplierChat({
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
      return SupplierChatMessageModel.fromJson(data);
    }
    return SupplierChatMessageModel.fromJson(payload);
  }

  Future<dynamic> triggerBalanceAlert({
    required String supplierId,
    Map<String, dynamic>? payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/suppliers/$supplierId/balance-alert',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<dynamic> dispatchAutoReminders({
    Map<String, dynamic>? payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/suppliers/auto-reminders',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<dynamic> sendEmailReminder({
    required String supplierId,
    Map<String, dynamic>? payload,
    String? accountEmail,
    String? branchId,
  }) async {
    return _api.post(
      '/suppliers/$supplierId/send-email',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // E. GST Verification
  Future<GstinVerificationResult> verifyGstin({
    required String gstin,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/compliance/verify-gstin',
      body: {'gstin': gstin.trim().toUpperCase()},
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return GstinVerificationResult.fromJson(data);
    }
    return const GstinVerificationResult(isValid: false, message: 'Unexpected verification response');
  }

  // Supporting read-only GET /purchases for due-date aging & procurement shares
  Future<List<SupplierPurchaseRecord>> getPurchasesForAging({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/purchases',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractSupplierJsonList(
      data,
      const ['purchases', 'orders', 'bills', 'items', 'records', 'rows'],
    ).map(SupplierPurchaseRecord.fromJson).where((p) => !p.isCancelled).toList();
  }
}

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/payment_models.dart';

/// Central repository for interacting with Cliks Business Payment APIs.
class PaymentsRepository {
  /// Returns an empty [PaymentReports] fallback.
  /// Removed the misrouted `ApiClient.get('/api/v1/payments/reports')` call
  /// that resolved against `https://api.bnxmail.com/api/v1/payments/reports` (401).
  /// Live payment reports are fetched via `PaymentTransactionRepository.getPaymentReports()`.
  static Future<PaymentReports> getPaymentReports() async {
    return PaymentReports(
      receivables: [],
      payables: [],
      accounts: [],
      overdueInvoices: [],
    );
  }

  /// Returns an empty list fallback.
  /// Removed the misrouted `ApiClient.get('/api/v1/bank-accounts')` call
  /// that resolved against `https://api.bnxmail.com/api/v1/bank-accounts` (401).
  /// Live bank accounts are fetched via `PaymentTransactionRepository.getBankAccounts()`.
  static Future<List<PaymentAccount>> getBankAccounts() async {
    return [];
  }

  /// Fetches a specific bank or cash account by its unique identifier.
  /// Calls: `GET /api/v1/bank-accounts/$id` with fallback to `getPaymentReports()`.
  static Future<PaymentAccount?> getAccountById(dynamic id) async {
    try {
      final res = await ApiClient.get('/api/v1/bank-accounts/$id');
      if (res is Map<String, dynamic>) {
        final data = res['data'];
        if (data is Map<String, dynamic>) {
          return PaymentAccount.fromJson(data);
        }
      }
    } catch (_) {}

    final reports = await getPaymentReports();
    try {
      return reports.accounts.firstWhere(
        (a) => a.id.toString() == id.toString(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Returns null fallback.
  /// Removed the misrouted `ApiClient.get('/api/v1/payments/outstanding')` call
  /// that resolved against `https://api.bnxmail.com/api/v1/payments/outstanding` (401).
  /// Live outstanding stats are fetched via `PaymentTransactionRepository.getOutstandingStats()`.
  static Future<OutstandingStats?> getOutstandingStats() async {
    return null;
  }

  /// Records an incoming customer payment receipt.
  /// Calls: `POST /api/v1/payments/receive`
  static Future<Map<String, dynamic>> receivePayment(ReceivePaymentRequest req) async {
    final res = await ApiClient.post(
      '/api/v1/payments/receive',
      body: req.toJson(),
    );
    if (res is Map<String, dynamic>) {
      if (res['success'] == false) {
        throw ApiException(
          statusCode: 400,
          message: res['message']?.toString() ?? 'Failed to record customer payment',
        );
      }
      return res;
    }
    return {'success': true};
  }

  /// Records an outgoing payment to a vendor or supplier.
  /// Calls: `POST /api/v1/payments/pay`
  static Future<Map<String, dynamic>> paySupplier(PaySupplierRequest req) async {
    final res = await ApiClient.post(
      '/api/v1/payments/pay',
      body: req.toJson(),
    );
    if (res is Map<String, dynamic>) {
      if (res['success'] == false) {
        throw ApiException(
          statusCode: 400,
          message: res['message']?.toString() ?? 'Failed to disburse supplier payment',
        );
      }
      return res;
    }
    return {'success': true};
  }

  /// Transfers funds between internal bank and cash accounts.
  /// Calls: `POST /api/v1/payments/transfer`
  static Future<Map<String, dynamic>> transferFunds(AccountTransferRequest req) async {
    final res = await ApiClient.post(
      '/api/v1/payments/transfer',
      body: req.toJson(),
    );
    if (res is Map<String, dynamic>) {
      if (res['success'] == false) {
        throw ApiException(
          statusCode: 400,
          message: res['message']?.toString() ?? 'Failed to execute internal fund transfer',
        );
      }
      return res;
    }
    return {'success': true};
  }

  /// Initiates a secure payment gateway session for mobile SDK checkout (Cashfree UPI / Cards).
  /// Calls: `POST /api/v1/payments/create-order`
  static Future<Map<String, dynamic>> createPaymentOrder(CreatePaymentOrderRequest req) async {
    final res = await ApiClient.post(
      '/api/v1/payments/create-order',
      body: req.toJson(),
    );
    if (res is Map<String, dynamic>) {
      if (res['success'] == false) {
        throw ApiException(
          statusCode: 400,
          message: res['message']?.toString() ?? 'Failed to create payment gateway order',
        );
      }
      return res;
    }
    return {'success': true};
  }

  /// Adds a new bank or cash account.
  /// Calls: `POST /api/v1/bank-accounts`
  static Future<PaymentAccount> createBankAccount(CreateBankAccountRequest req) async {
    final res = await ApiClient.post(
      '/api/v1/bank-accounts',
      body: req.toJson(),
    );
    if (res is Map<String, dynamic>) {
      if (res['success'] == false) {
        throw ApiException(
          statusCode: 400,
          message: res['message']?.toString() ?? 'Failed to create bank account',
        );
      }
      final data = res['data'];
      if (data is Map<String, dynamic>) {
        return PaymentAccount.fromJson(data);
      }
    }
    throw ApiException(statusCode: 500, message: 'Invalid server response for bank account creation');
  }

  /// Records a direct payment against an invoice.
  /// Calls: `POST /api/v1/billing/:id/payments`
  static Future<Map<String, dynamic>> recordInvoicePayment(
    dynamic invoiceId,
    RecordInvoicePaymentRequest req,
  ) async {
    final res = await ApiClient.post(
      '/api/v1/billing/$invoiceId/payments',
      body: req.toJson(),
    );
    if (res is Map<String, dynamic>) {
      if (res['success'] == false) {
        throw ApiException(
          statusCode: 400,
          message: res['message']?.toString() ?? 'Failed to record invoice payment',
        );
      }
      return res;
    }
    return {'success': true};
  }

  /// Fetches payment history for an invoice.
  /// Calls: `GET /api/v1/billing/:id/payments`
  static Future<List<InvoicePayment>> getInvoicePayments(dynamic invoiceId) async {
    final res = await ApiClient.get('/api/v1/billing/$invoiceId/payments');
    if (res is Map<String, dynamic>) {
      final data = res['data'];
      if (data is List) {
        return data
            .whereType<Map<String, dynamic>>()
            .map((e) => InvoicePayment.fromJson(e))
            .toList();
      }
    }
    return [];
  }

  /// Records an outgoing payment against a supplier purchase bill.
  /// Calls: `POST /api/v1/purchases/:id/payments`
  static Future<Map<String, dynamic>> recordPurchasePayment(
    dynamic purchaseId,
    RecordPurchasePaymentRequest req,
  ) async {
    final res = await ApiClient.post(
      '/api/v1/purchases/$purchaseId/payments',
      body: req.toJson(),
    );
    if (res is Map<String, dynamic>) {
      if (res['success'] == false) {
        throw ApiException(
          statusCode: 400,
          message: res['message']?.toString() ?? 'Failed to record purchase bill payment',
        );
      }
      return res;
    }
    return {'success': true};
  }

  /// Fetches payment details for a purchase bill.
  /// Calls: `GET /api/v1/purchases/:id/payments`
  static Future<PurchasePayment?> getPurchasePayments(dynamic purchaseId) async {
    final res = await ApiClient.get('/api/v1/purchases/$purchaseId/payments');
    if (res is Map<String, dynamic>) {
      final data = res['data'];
      if (data is Map<String, dynamic>) {
        return PurchasePayment.fromJson(data);
      }
    }
    return null;
  }

  /// Fetches scheduled/planned payments with optional query filters.
  /// Calls: `GET /v1/planned-payments` (Full URL: `https://cliks.beta-softnet.com/api/v1/planned-payments`)
  static Future<List<PlannedPayment>> getPlannedPayments({
    String? status,
    String? category,
    String? search,
    String? type,
    dynamic accountId,
    int? page,
    int? limit,
    String? sort,
    String? order,
    String? email,
  }) async {
    final queryParams = <String, String>{};
    if (status != null && status.isNotEmpty) queryParams['status'] = status;
    if (category != null && category.isNotEmpty) queryParams['category'] = category;
    if (search != null && search.isNotEmpty) queryParams['search'] = search;
    if (type != null && type.isNotEmpty) queryParams['type'] = type;
    if (accountId != null) queryParams['account_id'] = accountId.toString();
    if (page != null) queryParams['page'] = page.toString();
    if (limit != null) queryParams['limit'] = limit.toString();
    if (sort != null && sort.isNotEmpty) queryParams['sort'] = sort;
    if (order != null && order.isNotEmpty) queryParams['order'] = order;

    final res = await ApiClient.get(
      '/v1/planned-payments',
      queryParams: queryParams.isNotEmpty ? queryParams : null,
      email: email,
    );
    if (res is Map) {
      final map = Map<String, dynamic>.from(res);
      var data = map['data'] ?? map['plans'] ?? map['items'];
      if (data is Map) {
        data = data['data'] ?? data['plans'] ?? data['items'] ?? data['list'];
      }
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => PlannedPayment.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } else if (res is List) {
      return res
          .whereType<Map>()
          .map((e) => PlannedPayment.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return [];
  }

  /// Fetches a specific planned payment by ID.
  /// Calls: GET /v1/planned-payments/:id
  static Future<PlannedPayment?> getPlannedPaymentById(dynamic id, {String? email}) async {
    try {
      final res = await ApiClient.get('/v1/planned-payments/$id', email: email);
      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        final data = map['data'];
        if (data is Map) {
          return PlannedPayment.fromJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// Creates a planned/scheduled payment.
  /// Calls: POST /v1/planned-payments
  static Future<PlannedPayment> createPlannedPayment(CreatePlannedPaymentRequest req, {String? email}) async {
    final res = await ApiClient.post(
      '/v1/planned-payments',
      body: req.toJson(),
      email: email,
    );
    if (res is Map) {
      final map = Map<String, dynamic>.from(res);
      if (map['success'] == false && map['status'] != 'success') {
        throw ApiException(
          statusCode: 400,
          message: map['message']?.toString() ?? 'Failed to create planned payment',
        );
      }
      final data = map['data'];
      if (data is Map) {
        return PlannedPayment.fromJson(Map<String, dynamic>.from(data));
      }
    }
    throw ApiException(statusCode: 500, message: 'Invalid response creating planned payment');
  }

  /// Updates an existing scheduled payment.
  /// Calls: PATCH /v1/planned-payments/:id
  static Future<PlannedPayment> updatePlannedPayment(
    dynamic id,
    Map<String, dynamic> fields, {
    String? email,
  }) async {
    final res = await ApiClient.patch(
      '/v1/planned-payments/$id',
      body: fields,
      email: email,
    );
    if (res is Map) {
      final map = Map<String, dynamic>.from(res);
      final data = map['data'];
      if (data is Map) {
        return PlannedPayment.fromJson(Map<String, dynamic>.from(data));
      }
    }
    throw ApiException(statusCode: 500, message: 'Failed to update planned payment');
  }

  /// Marks a scheduled payment as paid.
  /// Calls: PATCH /v1/planned-payments/:id/mark-paid
  static Future<void> markPlannedPaymentPaid(dynamic id, {String? email}) async {
    final res = await ApiClient.patch(
      '/v1/planned-payments/$id/mark-paid',
      body: {},
      email: email,
    );
    if (res is Map<String, dynamic> && res['success'] == false) {
      throw ApiException(
        statusCode: 400,
        message: res['message']?.toString() ?? 'Failed to mark planned payment as paid',
      );
    }
  }

  /// Deletes a scheduled payment.
  /// Calls: DELETE /v1/planned-payments/:id
  static Future<void> deletePlannedPayment(dynamic id, {String? email}) async {
    final res = await ApiClient.delete('/v1/planned-payments/$id', email: email);
    if (res is Map<String, dynamic> && res['success'] == false) {
      throw ApiException(
        statusCode: 400,
        message: res['message']?.toString() ?? 'Failed to delete planned payment',
      );
    }
  }
}
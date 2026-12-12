import '../models/accounting_models.dart';
import '../services/accounting_api_service.dart';

/// Repository mapping all 19 documented Accounting endpoints into typed models.
class AccountingRepository {
  final AccountingApiService _api;

  AccountingRepository({AccountingApiService? apiService})
      : _api = apiService ?? AccountingApiService();

  // A. Settings
  Future<AccountingSettingsModel> getSettings({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/settings',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return AccountingSettingsModel.fromJson(data);
    }
    return const AccountingSettingsModel();
  }

  Future<AccountingSettingsModel> updateSettings({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.put(
      '/settings',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return AccountingSettingsModel.fromJson(data);
    }
    return AccountingSettingsModel.fromJson(payload);
  }

  // B. Profit & Loss
  Future<ProfitLossModel> getProfitLoss({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/accounting/profit-loss',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return ProfitLossModel.fromJson(data);
    }
    return const ProfitLossModel();
  }

  // C. Balance Sheet
  Future<BalanceSheetModel> getBalanceSheet({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/accounting/balance-sheet',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return BalanceSheetModel.fromJson(data);
    }
    return const BalanceSheetModel();
  }

  // D. Ledger / Day Book
  Future<List<LedgerEntryModel>> getLedger({
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
  }) async {
    final data = await _api.get(
      '/accounting/ledger',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParameters: queryParameters,
    );
    return extractJsonList(data, const ['entries', 'ledger', 'items', 'records', 'rows'])
        .map(LedgerEntryModel.fromJson)
        .toList();
  }

  Future<LedgerEntryModel> createLedgerEntry({
    required String entryType,
    required String date,
    required double amount,
    required String category,
    required String mode,
    String notes = '',
    String status = 'Completed',
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = {
      'entry_type': entryType.toLowerCase(),
      'date': date,
      'amount': amount,
      'category': category,
      'mode': mode,
      'notes': notes,
      'status': status,
    };
    final data = await _api.post(
      '/accounting/ledger',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return LedgerEntryModel.fromJson(data);
    }
    return LedgerEntryModel.fromJson(payload);
  }

  // E. Accounting Expenses
  Future<List<AccountingExpenseModel>> getExpenses({
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
  }) async {
    final data = await _api.get(
      '/accounting/expenses',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParameters: queryParameters,
    );
    return extractJsonList(data, const ['expenses', 'items', 'records', 'rows'])
        .map(AccountingExpenseModel.fromJson)
        .toList();
  }

  // F. Cash & Bank Accounts
  Future<List<AccountingBankAccountModel>> getBankAccounts({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/accounting/bank-accounts',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractJsonList(data, const ['accounts', 'bankAccounts', 'items', 'rows'])
        .map(AccountingBankAccountModel.fromJson)
        .toList();
  }

  Future<AccountingBankAccountModel> createBankAccount({
    required String bankName,
    required String accountHolder,
    required String accountNumber,
    required String ifsc,
    required String branch,
    required double currentBalance,
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = {
      'bank_name': bankName,
      'account_holder': accountHolder,
      'account_number': accountNumber,
      'ifsc': ifsc,
      'branch': branch,
      'current_balance': currentBalance,
    };
    final data = await _api.post(
      '/accounting/bank-accounts',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return AccountingBankAccountModel.fromJson(data);
    }
    return AccountingBankAccountModel.fromJson(payload);
  }

  Future<AccountingBankAccountModel> updateBankAccount({
    required String accountId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.put(
      '/accounting/accounts/$accountId',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return AccountingBankAccountModel.fromJson(data);
    }
    return AccountingBankAccountModel.fromJson(payload);
  }

  Future<void> deleteBankAccount({
    required String accountId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/accounting/accounts/$accountId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> depositToAccount({
    required String accountId,
    required double amount,
    required String notes,
    required String date,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/accounting/accounts/$accountId/deposit',
      body: {
        'amount': amount,
        'notes': notes,
        'date': date,
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> withdrawFromAccount({
    required String accountId,
    required double amount,
    required String notes,
    required String date,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/accounting/accounts/$accountId/withdraw',
      body: {
        'amount': amount,
        'notes': notes,
        'date': date,
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> transferBetweenAccounts({
    required dynamic fromAccId,
    required dynamic toAccId,
    required double amount,
    required String notes,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/accounting/accounts/transfer',
      body: {
        'from_acc_id': fromAccId,
        'to_acc_id': toAccId,
        'amount': amount,
        'notes': notes,
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // G. Receivables & Payables
  Future<List<ReceivableInvoiceModel>> getBillingInvoices({
    String? accountEmail,
    String? branchId,
    Map<String, String>? queryParameters,
  }) async {
    final data = await _api.get(
      '/billing/invoices',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParameters: queryParameters,
    );
    return extractJsonList(data, const ['invoices', 'items', 'records', 'rows'])
        .map(ReceivableInvoiceModel.fromJson)
        .toList();
  }

  Future<void> recordInvoicePayment({
    required String invoiceId,
    required double amount,
    required String mode,
    String? date,
    String? notes,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/billing/invoices/$invoiceId/payments',
      body: {
        'amount': amount,
        'mode': mode,
        if (date != null && date.isNotEmpty) 'date': date,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<List<PayablePurchaseModel>> getPurchases({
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
    return extractJsonList(data, const ['purchases', 'items', 'records', 'rows'])
        .map(PayablePurchaseModel.fromJson)
        .toList();
  }

  Future<List<CustomerSummaryModel>> getCustomers({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/crm/customers',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractJsonList(
      data,
      const ['customers', 'customerList', 'customer_list', 'items', 'records', 'rows'],
    ).map(CustomerSummaryModel.fromJson).toList();
  }

  // H. GST Reconciliations
  Future<List<GstReconciliationModel>> getGstReconciliations({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/gst/reconciliations',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractJsonList(data, const ['reconciliations', 'items', 'records', 'rows'])
        .map(GstReconciliationModel.fromJson)
        .toList();
  }
}

// Accounting-specific data models mapped strictly from backend API contracts.
// No hardcoded or dummy financial values are generated anywhere in these models.

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }
  return 0.0;
}

int _toInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? 0;
  return 0;
}

String _toStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

List<Map<String, dynamic>> _extractList(dynamic data, [List<String> keys = const ['items', 'records', 'rows', 'list', 'data']]) {
  if (data is List) {
    return data.whereType<Map<String, dynamic>>().toList();
  }
  if (data is Map<String, dynamic>) {
    for (final key in keys) {
      final v = data[key];
      if (v is List) {
        return v.whereType<Map<String, dynamic>>().toList();
      }
    }
  }
  return const [];
}

class AccountingSettingsModel {
  final bool accountingEnabled;
  final bool autoSyncInvoices;
  final bool gstEnabled;
  final String financialYearStart;
  final String currency;
  final Map<String, dynamic> raw;

  const AccountingSettingsModel({
    this.accountingEnabled = true,
    this.autoSyncInvoices = true,
    this.gstEnabled = true,
    this.financialYearStart = '',
    this.currency = 'INR',
    this.raw = const {},
  });

  factory AccountingSettingsModel.fromJson(Map<String, dynamic> json) {
    return AccountingSettingsModel(
      accountingEnabled: json['accounting_enabled'] as bool? ??
          json['accountingEnabled'] as bool? ??
          json['enableAccounting'] as bool? ??
          true,
      autoSyncInvoices: json['auto_sync_invoices'] as bool? ??
          json['autoSyncInvoices'] as bool? ??
          true,
      gstEnabled: json['gst_enabled'] as bool? ??
          json['gstEnabled'] as bool? ??
          true,
      financialYearStart: _toStr(json['financial_year_start'] ?? json['financialYearStart']),
      currency: _toStr(json['currency'], 'INR'),
      raw: Map<String, dynamic>.from(json),
    );
  }

  Map<String, dynamic> toUpdateJson() => {
        'accounting_enabled': accountingEnabled,
        'auto_sync_invoices': autoSyncInvoices,
        'gst_enabled': gstEnabled,
        if (financialYearStart.isNotEmpty) 'financial_year_start': financialYearStart,
        'currency': currency,
      };
}

class ProfitLossCategoryItem {
  final String category;
  final double amount;

  const ProfitLossCategoryItem({
    required this.category,
    required this.amount,
  });

  factory ProfitLossCategoryItem.fromJson(Map<String, dynamic> json) {
    return ProfitLossCategoryItem(
      category: _toStr(json['category'] ?? json['name'] ?? json['label'], 'Uncategorized'),
      amount: _toDouble(json['amount'] ?? json['total'] ?? json['value']),
    );
  }
}

class ProfitLossModel {
  final double totalIncome;
  final double totalExpenses;
  final double netProfit;
  final List<ProfitLossCategoryItem> revenueBreakdown;
  final List<ProfitLossCategoryItem> expenseBreakdown;

  const ProfitLossModel({
    this.totalIncome = 0.0,
    this.totalExpenses = 0.0,
    this.netProfit = 0.0,
    this.revenueBreakdown = const [],
    this.expenseBreakdown = const [],
  });

  factory ProfitLossModel.fromJson(Map<String, dynamic> json) {
    var totalInc = _toDouble(
      json['totalIncome'] ??
          json['total_income'] ??
          json['grossRevenue'] ??
          json['gross_revenue'] ??
          json['totalRevenue'] ??
          json['total_revenue'] ??
          json['grossIncome'] ??
          json['gross_income'] ??
          json['revenue'] ??
          json['income'] ??
          json['totalSales'] ??
          json['total_sales'],
    );
    final totalExp = _toDouble(
      json['totalExpenses'] ??
          json['total_expenses'] ??
          json['expenses'] ??
          json['totalExpense'] ??
          json['total_expense'],
    );

    final revList = _extractList(json['revenueBreakdown'] ?? json['revenue_breakdown'] ?? json['incomeByCategory'])
        .map(ProfitLossCategoryItem.fromJson)
        .toList();
    final expList = _extractList(json['expenseBreakdown'] ?? json['expense_breakdown'] ?? json['expensesByCategory'])
        .map(ProfitLossCategoryItem.fromJson)
        .toList();

    final hasExplicitNet = json.containsKey('netProfit') || json.containsKey('net_profit');
    final rawNet = hasExplicitNet ? _toDouble(json['netProfit'] ?? json['net_profit']) : 0.0;

    if (totalInc == 0.0 && revList.isNotEmpty) {
      totalInc = revList.fold<double>(0.0, (sum, item) => sum + item.amount);
    }
    if (totalInc == 0.0 && hasExplicitNet && rawNet != 0.0) {
      totalInc = rawNet + totalExp;
    }

    final net = hasExplicitNet ? rawNet : (totalInc - totalExp);

    return ProfitLossModel(
      totalIncome: totalInc,
      totalExpenses: totalExp,
      netProfit: net,
      revenueBreakdown: revList,
      expenseBreakdown: expList,
    );
  }
}

class BalanceSheetModel {
  final double cashInHand;
  final double bankBalance;
  final double inventoryValue;
  final double accountsReceivable;
  final double fixedAssets;
  final double totalAssets;
  final double accountsPayable;
  final double gstPayable;
  final double loansCredit;
  final double ownersEquity;
  final double retainedEarnings;
  final double otherLiabilities;
  final double totalLiabilitiesAndEquity;

  const BalanceSheetModel({
    this.cashInHand = 0.0,
    this.bankBalance = 0.0,
    this.inventoryValue = 0.0,
    this.accountsReceivable = 0.0,
    this.fixedAssets = 0.0,
    this.totalAssets = 0.0,
    this.accountsPayable = 0.0,
    this.gstPayable = 0.0,
    this.loansCredit = 0.0,
    this.ownersEquity = 0.0,
    this.retainedEarnings = 0.0,
    this.otherLiabilities = 0.0,
    this.totalLiabilitiesAndEquity = 0.0,
  });

  factory BalanceSheetModel.fromJson(Map<String, dynamic> json) {
    final assetsMap = json['assets'] is Map<String, dynamic> ? json['assets'] as Map<String, dynamic> : json;
    final liabMap = json['liabilities'] is Map<String, dynamic>
        ? json['liabilities'] as Map<String, dynamic>
        : (json['liabilitiesAndEquity'] is Map<String, dynamic>
            ? json['liabilitiesAndEquity'] as Map<String, dynamic>
            : json);
    final equityMap = json['equity'] is Map<String, dynamic> ? json['equity'] as Map<String, dynamic> : liabMap;

    final cash = _toDouble(assetsMap['cashInHand'] ?? assetsMap['cash_in_hand'] ?? assetsMap['cash']);
    final bank = _toDouble(assetsMap['bankBalance'] ?? assetsMap['bank_balance'] ?? assetsMap['bank']);
    final inventory = _toDouble(assetsMap['inventoryValue'] ?? assetsMap['inventory_value'] ?? assetsMap['inventory']);
    final ar = _toDouble(assetsMap['accountsReceivable'] ?? assetsMap['accounts_receivable'] ?? assetsMap['receivables']);
    final fixed = _toDouble(assetsMap['fixedAssets'] ?? assetsMap['fixed_assets']);
    final totalA = json.containsKey('totalAssets') || assetsMap.containsKey('total') || json.containsKey('total_assets')
        ? _toDouble(json['totalAssets'] ?? json['total_assets'] ?? assetsMap['total'])
        : (cash + bank + inventory + ar + fixed);

    final ap = _toDouble(liabMap['accountsPayable'] ?? liabMap['accounts_payable'] ?? liabMap['payables']);
    final gst = _toDouble(liabMap['gstPayable'] ?? liabMap['gst_payable'] ?? json['gstPayable']);
    final loans = _toDouble(liabMap['loansCredit'] ?? liabMap['loans_credit'] ?? liabMap['loans']);
    final otherL = _toDouble(liabMap['otherLiabilities'] ?? liabMap['other_liabilities']);
    final equity = _toDouble(equityMap['ownersEquity'] ?? equityMap['owners_equity'] ?? equityMap['capital']);
    final retained = _toDouble(equityMap['retainedEarnings'] ?? equityMap['retained_earnings']);
    final totalLE = json.containsKey('totalLiabilitiesAndEquity') || json.containsKey('total_liabilities_and_equity')
        ? _toDouble(json['totalLiabilitiesAndEquity'] ?? json['total_liabilities_and_equity'])
        : (ap + gst + loans + otherL + equity + retained);

    return BalanceSheetModel(
      cashInHand: cash,
      bankBalance: bank,
      inventoryValue: inventory,
      accountsReceivable: ar,
      fixedAssets: fixed,
      totalAssets: totalA,
      accountsPayable: ap,
      gstPayable: gst,
      loansCredit: loans,
      ownersEquity: equity,
      retainedEarnings: retained,
      otherLiabilities: otherL,
      totalLiabilitiesAndEquity: totalLE,
    );
  }
}

class LedgerEntryModel {
  final String id;
  final String entryType; // 'income' or 'expense'
  final String date;
  final double amount;
  final String category;
  final String mode;
  final String notes;
  final String status;
  final String createdAt;

  const LedgerEntryModel({
    required this.id,
    required this.entryType,
    required this.date,
    required this.amount,
    required this.category,
    required this.mode,
    this.notes = '',
    this.status = 'Completed',
    this.createdAt = '',
  });

  bool get isIncome => entryType.toLowerCase() == 'income';

  factory LedgerEntryModel.fromJson(Map<String, dynamic> json) {
    return LedgerEntryModel(
      id: _toStr(json['id'] ?? json['_id']),
      entryType: _toStr(json['entry_type'] ?? json['entryType'] ?? json['type'], 'expense').toLowerCase(),
      date: _toStr(json['date'] ?? json['created_at'] ?? json['createdAt']),
      amount: _toDouble(json['amount']),
      category: _toStr(json['category'], 'General'),
      mode: _toStr(json['mode'] ?? json['payment_mode'] ?? json['paymentMode'], 'Cash'),
      notes: _toStr(json['notes'] ?? json['description']),
      status: _toStr(json['status'], 'Completed'),
      createdAt: _toStr(json['created_at'] ?? json['createdAt'] ?? json['date']),
    );
  }

  Map<String, dynamic> toCreateJson() => {
        'entry_type': entryType.toLowerCase(),
        'date': date,
        'amount': amount,
        'category': category,
        'mode': mode,
        'notes': notes,
        'status': status,
      };
}

class AccountingExpenseModel {
  final String id;
  final String category;
  final String description;
  final String date;
  final String status;
  final double amount;
  final String mode;

  const AccountingExpenseModel({
    required this.id,
    required this.category,
    required this.description,
    required this.date,
    required this.status,
    required this.amount,
    this.mode = '',
  });

  factory AccountingExpenseModel.fromJson(Map<String, dynamic> json) {
    return AccountingExpenseModel(
      id: _toStr(json['id'] ?? json['_id']),
      category: _toStr(json['category'], 'General'),
      description: _toStr(json['description'] ?? json['title'] ?? json['notes'], ''),
      date: _toStr(json['date'] ?? json['created_at'] ?? json['createdAt']),
      status: _toStr(json['status'], 'Completed'),
      amount: _toDouble(json['amount']),
      mode: _toStr(json['payment_mode'] ?? json['mode'] ?? json['paymentMode']),
    );
  }
}

class AccountingBankAccountModel {
  final String id;
  final String bankName;
  final String accountHolder;
  final String accountNumber;
  final String ifsc;
  final String branch;
  final double currentBalance;
  final double totalIncome;
  final double totalExpenses;
  final String lastTransactionDate;
  final String accountType;
  final String status;

  const AccountingBankAccountModel({
    required this.id,
    required this.bankName,
    required this.accountHolder,
    this.accountNumber = '',
    this.ifsc = '',
    this.branch = '',
    this.currentBalance = 0.0,
    this.totalIncome = 0.0,
    this.totalExpenses = 0.0,
    this.lastTransactionDate = '',
    this.accountType = 'Bank',
    this.status = 'Active',
  });

  String get maskedAccountNumber {
    final trimmed = accountNumber.trim();
    if (trimmed.length <= 4) return trimmed;
    return '•••• ${trimmed.substring(trimmed.length - 4)}';
  }

  factory AccountingBankAccountModel.fromJson(Map<String, dynamic> json) {
    return AccountingBankAccountModel(
      id: _toStr(json['id'] ?? json['_id']),
      bankName: _toStr(json['bank_name'] ?? json['bankName'] ?? json['account_name'] ?? json['name'], 'Account'),
      accountHolder: _toStr(json['account_holder'] ?? json['accountHolder'] ?? json['holder']),
      accountNumber: _toStr(json['account_number'] ?? json['accountNumber']),
      ifsc: _toStr(json['ifsc'] ?? json['ifsc_code']),
      branch: _toStr(json['branch'] ?? json['branch_name']),
      currentBalance: _toDouble(json['current_balance'] ?? json['currentBalance'] ?? json['balance']),
      totalIncome: _toDouble(json['total_income'] ?? json['totalIncome'] ?? json['income']),
      totalExpenses: _toDouble(json['total_expenses'] ?? json['totalExpenses'] ?? json['expenses']),
      lastTransactionDate: _toStr(json['last_transaction_date'] ?? json['lastTransactionDate'] ?? json['updated_at']),
      accountType: _toStr(json['account_type'] ?? json['accountType'] ?? json['type'], 'Bank'),
      status: _toStr(json['status'], 'Active'),
    );
  }
}

class ReceivableInvoiceModel {
  final String id;
  final String invoiceNumber;
  final String customerName;
  final String customerId;
  final String dueDate;
  final String invoiceDate;
  final double totalAmount;
  final double paidAmount;
  final double pendingAmount;
  final String status;

  const ReceivableInvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.customerName,
    this.customerId = '',
    this.dueDate = '',
    this.invoiceDate = '',
    this.totalAmount = 0.0,
    this.paidAmount = 0.0,
    this.pendingAmount = 0.0,
    this.status = 'Pending',
  });

  factory ReceivableInvoiceModel.fromJson(Map<String, dynamic> json) {
    final total = _toDouble(json['total_amount'] ?? json['totalAmount'] ?? json['total'] ?? json['amount']);
    final paid = _toDouble(json['paid_amount'] ?? json['paidAmount'] ?? json['amount_paid']);
    final pending = json.containsKey('pending_amount') || json.containsKey('pendingAmount') || json.containsKey('due_amount') || json.containsKey('balance_due')
        ? _toDouble(json['pending_amount'] ?? json['pendingAmount'] ?? json['due_amount'] ?? json['balance_due'])
        : (total - paid).clamp(0.0, double.infinity);

    final custObj = json['customer'];
    final custName = custObj is Map<String, dynamic>
        ? _toStr(custObj['name'] ?? custObj['business_name'], 'Customer')
        : _toStr(json['customer_name'] ?? json['customerName'] ?? json['client_name'] ?? json['partyName'], 'Customer');

    return ReceivableInvoiceModel(
      id: _toStr(json['id'] ?? json['_id']),
      invoiceNumber: _toStr(json['invoice_number'] ?? json['invoiceNumber'] ?? json['invNumber'] ?? json['id']),
      customerName: custName,
      customerId: _toStr(json['customer_id'] ?? json['customerId'] ?? (custObj is Map ? custObj['id'] : null)),
      dueDate: _toStr(json['due_date'] ?? json['dueDate']),
      invoiceDate: _toStr(json['invoice_date'] ?? json['invoiceDate'] ?? json['created_at']),
      totalAmount: total,
      paidAmount: paid,
      pendingAmount: pending,
      status: _toStr(json['status'] ?? json['payment_status'], pending <= 0 ? 'Paid' : 'Pending'),
    );
  }
}

class PayablePurchaseModel {
  final String id;
  final String invoiceNumber;
  final String supplierName;
  final String dueDate;
  final double totalAmount;
  final double paidAmount;
  final double outstandingAmount;
  final String status;

  const PayablePurchaseModel({
    required this.id,
    required this.invoiceNumber,
    required this.supplierName,
    this.dueDate = '',
    this.totalAmount = 0.0,
    this.paidAmount = 0.0,
    this.outstandingAmount = 0.0,
    this.status = 'Pending',
  });

  factory PayablePurchaseModel.fromJson(Map<String, dynamic> json) {
    final total = _toDouble(json['total_amount'] ?? json['totalAmount'] ?? json['amount']);
    final paid = _toDouble(json['paid_amount'] ?? json['paidAmount']);
    final due = json.containsKey('due_amount') || json.containsKey('pending_amount') || json.containsKey('outstanding_amount')
        ? _toDouble(json['due_amount'] ?? json['pending_amount'] ?? json['outstanding_amount'])
        : (total - paid).clamp(0.0, double.infinity);

    final supObj = json['supplier'];
    final supName = supObj is Map<String, dynamic>
        ? _toStr(supObj['name'] ?? supObj['business_name'], 'Supplier')
        : _toStr(json['supplier_name'] ?? json['supplierName'], 'Supplier');

    return PayablePurchaseModel(
      id: _toStr(json['id'] ?? json['_id']),
      invoiceNumber: _toStr(json['bill_number'] ?? json['po_number'] ?? json['invoice_number'] ?? json['id']),
      supplierName: supName,
      dueDate: _toStr(json['due_date'] ?? json['dueDate']),
      totalAmount: total,
      paidAmount: paid,
      outstandingAmount: due,
      status: _toStr(json['payment_status'] ?? json['status'], due <= 0 ? 'Paid' : 'Pending'),
    );
  }
}

class CustomerSummaryModel {
  final String id;
  final String name;
  final String businessName;
  final String phone;
  final String email;
  final double outstanding;

  const CustomerSummaryModel({
    required this.id,
    required this.name,
    this.businessName = '',
    this.phone = '',
    this.email = '',
    this.outstanding = 0.0,
  });

  CustomerSummaryModel copyWith({
    String? id,
    String? name,
    String? businessName,
    String? phone,
    String? email,
    double? outstanding,
  }) {
    return CustomerSummaryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      businessName: businessName ?? this.businessName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      outstanding: outstanding ?? this.outstanding,
    );
  }

  factory CustomerSummaryModel.fromJson(Map<String, dynamic> json) {
    final custName = _toStr(
      json['name'] ??
          json['customer_name'] ??
          json['customerName'] ??
          json['business_name'] ??
          json['businessName'] ??
          json['company_name'] ??
          json['companyName'],
      'Customer',
    );
    return CustomerSummaryModel(
      id: _toStr(json['id'] ?? json['_id'] ?? json['customer_id'] ?? json['customerId']),
      name: custName,
      businessName: _toStr(json['business_name'] ?? json['businessName']),
      phone: _toStr(
        json['phone'] ??
            json['mobile'] ??
            json['phone_number'] ??
            json['phoneNumber'] ??
            json['mobile_number'] ??
            json['contact'],
      ),
      email: _toStr(json['email'] ?? json['customer_email']),
      outstanding: _toDouble(
        json['outstanding'] ??
            json['outstanding_balance'] ??
            json['outstandingBalance'] ??
            json['balance'] ??
            json['pending_amount'] ??
            json['pendingAmount'] ??
            json['due_amount'] ??
            json['dueAmount'] ??
            json['total_due'] ??
            json['totalDue'],
      ),
    );
  }
}

class GstReconciliationModel {
  final String id;
  final String period;
  final String returnType; // GSTR-1, GSTR-3B, GSTR-2A/2B, etc.
  final double gstPayable;
  final double inputTaxCredit;
  final String reconciliationStatus;
  final String filingStatus;
  final Map<String, dynamic> raw;

  const GstReconciliationModel({
    required this.id,
    required this.period,
    this.returnType = '',
    this.gstPayable = 0.0,
    this.inputTaxCredit = 0.0,
    this.reconciliationStatus = '',
    this.filingStatus = '',
    this.raw = const {},
  });

  factory GstReconciliationModel.fromJson(Map<String, dynamic> json) {
    return GstReconciliationModel(
      id: _toStr(json['id'] ?? json['_id']),
      period: _toStr(json['period'] ?? json['reporting_period'] ?? json['month'] ?? json['return_period'], 'N/A'),
      returnType: _toStr(json['return_type'] ?? json['type'] ?? json['form'], 'GST'),
      gstPayable: _toDouble(json['gst_payable'] ?? json['gstPayable'] ?? json['tax_payable'] ?? json['output_tax']),
      inputTaxCredit: _toDouble(json['input_tax_credit'] ?? json['itc'] ?? json['itc_available']),
      reconciliationStatus: _toStr(json['reconciliation_status'] ?? json['status'], 'Pending'),
      filingStatus: _toStr(json['filing_status'] ?? json['action_status'] ?? json['status'], 'Pending'),
      raw: Map<String, dynamic>.from(json),
    );
  }
}

int parseIntSafely(dynamic value) => _toInt(value);
List<Map<String, dynamic>> extractJsonList(dynamic data, [List<String> keys = const ['items', 'records', 'rows', 'list', 'data']]) =>
    _extractList(data, keys);

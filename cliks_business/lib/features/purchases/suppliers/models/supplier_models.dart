double _sToDouble(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  final parsed = double.tryParse(value.toString().replaceAll(',', '').trim());
  return parsed ?? fallback;
}

int _sToInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.round();
  final parsed = double.tryParse(value.toString().replaceAll(',', '').trim());
  return parsed?.round() ?? fallback;
}

String _sToStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  final s = value.toString().trim();
  return s.isEmpty ? fallback : s;
}

bool _sToBool(dynamic value, [bool fallback = false]) {
  if (value == null) return fallback;
  if (value is bool) return value;
  final s = value.toString().trim().toLowerCase();
  if (s == 'true' || s == '1' || s == 'yes') return true;
  if (s == 'false' || s == '0' || s == 'no') return false;
  return fallback;
}

/// Normalizes array responses from wrapped maps or raw lists.
List<Map<String, dynamic>> extractSupplierJsonList(
  dynamic raw, [
  List<String> keys = const [
    'suppliers',
    'ledger',
    'entries',
    'transactions',
    'messages',
    'chats',
    'purchases',
    'orders',
    'bills',
    'items',
    'records',
    'rows',
    'data',
  ],
]) {
  if (raw is List) {
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
  if (raw is Map) {
    final map = Map<String, dynamic>.from(raw);
    for (final k in keys) {
      final candidate = map[k];
      if (candidate is List) {
        return candidate
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
  }
  return const [];
}

class SupplierRecord {
  final String id;
  final String code;
  final String name;
  final String company;
  final String contactPerson;
  final String supplierType;
  final String phone;
  final String altPhone;
  final String email;
  final String website;
  final String gstin;
  final String pan;
  final String taxRegistration;
  final String stateOfSupply;
  final String address;
  final String shippingAddress;
  final String city;
  final String pincode;
  final String bankAccount;
  final String ifscCode;
  final String upiId;
  final double creditLimit;
  final String paymentTerms;
  final double openingBalance;
  final double outstandingBalance;
  final double advanceBalance;
  final double totalProcured;
  final String status;
  final bool isConnected;
  final bool isActive;
  final bool isDeleted;
  final String createdAt;

  const SupplierRecord({
    required this.id,
    this.code = '',
    required this.name,
    this.company = '',
    this.contactPerson = '',
    this.supplierType = 'Local Supplier',
    this.phone = '',
    this.altPhone = '',
    this.email = '',
    this.website = '',
    this.gstin = '',
    this.pan = '',
    this.taxRegistration = '',
    this.stateOfSupply = '',
    this.address = '',
    this.shippingAddress = '',
    this.city = '',
    this.pincode = '',
    this.bankAccount = '',
    this.ifscCode = '',
    this.upiId = '',
    this.creditLimit = 0.0,
    this.paymentTerms = 'Net 30',
    this.openingBalance = 0.0,
    this.outstandingBalance = 0.0,
    this.advanceBalance = 0.0,
    this.totalProcured = 0.0,
    this.status = 'Active',
    this.isConnected = false,
    this.isActive = true,
    this.isDeleted = false,
    this.createdAt = '',
  });

  bool get isRegisteredGstin {
    final g = gstin.trim().toUpperCase();
    return g.isNotEmpty && g != 'UNREGISTERED' && g != 'N/A' && g != '—';
  }

  /// Signed payable: positive = we owe supplier; negative = supplier advance.
  double get signedPayable {
    if (advanceBalance > 0 && outstandingBalance <= 0) {
      return -advanceBalance;
    }
    return outstandingBalance;
  }

  bool get hasAdvance => signedPayable < 0 || advanceBalance > 0;

  double get payableDueAmount => signedPayable > 0 ? signedPayable : 0.0;

  double get advanceOutflowAmount {
    if (advanceBalance > 0) return advanceBalance;
    if (signedPayable < 0) return signedPayable.abs();
    return 0.0;
  }

  String get displayCode => code.isNotEmpty ? code : (id.isNotEmpty ? 'SUP-$id' : 'SUP');

  String get displayStatus {
    if (isConnected) return 'CONNECTED';
    if (!isActive) return 'INACTIVE';
    return status.toUpperCase();
  }

  String get displayStatusSubtitle =>
      isConnected ? 'Connected on Cliks' : (isActive ? 'Active Vendor' : 'Inactive');

  factory SupplierRecord.fromJson(Map<String, dynamic> json) {
    final idStr = _sToStr(json['id'] ?? json['_id'] ?? json['supplier_id']);
    final codeStr = _sToStr(
      json['supplier_code'] ?? json['supplierCode'] ?? json['code'],
      idStr.isNotEmpty ? 'SUP-$idStr' : '',
    );
    final rawOutstanding = _sToDouble(
      json['outstanding_balance'] ??
          json['outstandingBalance'] ??
          json['running_payable'] ??
          json['runningPayable'] ??
          json['balance'] ??
          json['payable_balance'],
    );
    final rawAdvance = _sToDouble(
      json['advance_balance'] ??
          json['advanceBalance'] ??
          json['advance_paid'] ??
          json['advancePaid'] ??
          json['advance_amount'],
    );
    final statusStr = _sToStr(json['status'] ?? json['connection_status'], 'Active');
    final statusUpper = statusStr.toUpperCase();
    final isConn = _sToBool(json['is_connected'] ?? json['isConnected'] ?? json['is_network']) ||
        statusUpper.contains('CONNECT');
    final isAct = _sToBool(json['is_active'] ?? json['isActive'] ?? json['active'], true) &&
        !statusUpper.contains('INACTIVE');
    final isDel = _sToBool(json['is_deleted'] ?? json['isDeleted']) ||
        statusUpper.contains('DELETE');

    final gstinStr = _sToStr(
      json['gstin'] ?? json['gst_number'] ?? json['gstNumber'],
      'Unregistered',
    );
    final panStr = _sToStr(json['pan'] ?? json['pan_number'] ?? json['panNumber'], 'N/A');

    return SupplierRecord(
      id: idStr,
      code: codeStr,
      name: _sToStr(json['name'] ?? json['supplier_name'] ?? json['business_name'], 'Supplier'),
      company: _sToStr(json['company'] ?? json['company_name'] ?? json['legal_name']),
      contactPerson: _sToStr(
        json['contact_person'] ?? json['contactPerson'] ?? json['contact_name'],
      ),
      supplierType: _sToStr(
        json['supplier_type'] ?? json['supplierType'] ?? json['type'],
        'Local Supplier',
      ),
      phone: _sToStr(json['phone'] ?? json['mobile'] ?? json['contact_phone']),
      altPhone: _sToStr(json['alt_phone'] ?? json['alternate_phone'] ?? json['altPhone']),
      email: _sToStr(json['email'] ?? json['supplier_email']),
      website: _sToStr(json['website']),
      gstin: gstinStr,
      pan: panStr,
      taxRegistration: _sToStr(
        json['tax_registration'] ?? json['taxRegistration'],
        (gstinStr.isNotEmpty && gstinStr.toUpperCase() != 'UNREGISTERED')
            ? 'Registered Business'
            : 'Unregistered',
      ),
      stateOfSupply: _sToStr(json['state_of_supply'] ?? json['state']),
      address: _sToStr(json['address'] ?? json['billing_address'] ?? json['billingAddress']),
      shippingAddress: _sToStr(json['shipping_address'] ?? json['shippingAddress']),
      city: _sToStr(json['city']),
      pincode: _sToStr(json['pincode'] ?? json['zip']),
      bankAccount: _sToStr(json['bank_account'] ?? json['bankAccount'] ?? json['account_number']),
      ifscCode: _sToStr(json['ifsc'] ?? json['ifsc_code'] ?? json['ifscCode']),
      upiId: _sToStr(json['upi_id'] ?? json['upiId']),
      creditLimit: _sToDouble(json['credit_limit'] ?? json['creditLimit']),
      paymentTerms: _sToStr(
        json['payment_terms'] ?? json['credit_terms'] ?? json['creditTerms'],
        'Net 30',
      ),
      openingBalance: _sToDouble(json['opening_balance'] ?? json['openingBalance']),
      outstandingBalance: rawOutstanding,
      advanceBalance: rawAdvance,
      totalProcured: _sToDouble(
        json['total_procured'] ??
            json['totalProcured'] ??
            json['total_purchases'] ??
            json['total_bought'],
      ),
      status: statusStr,
      isConnected: isConn,
      isActive: isAct,
      isDeleted: isDel,
      createdAt: _sToStr(json['created_at'] ?? json['createdAt']),
    );
  }
}

class SupplierLedgerEntryModel {
  final String id;
  final String date;
  final String description;
  final String referenceNumber;
  final String transactionType;
  final double? debit;
  final double? credit;
  final double runningBalance;
  final String status;

  const SupplierLedgerEntryModel({
    this.id = '',
    required this.date,
    required this.description,
    this.referenceNumber = '',
    this.transactionType = '',
    this.debit,
    this.credit,
    required this.runningBalance,
    this.status = '',
  });

  factory SupplierLedgerEntryModel.fromJson(Map<String, dynamic> json) {
    final typeStr = _sToStr(
      json['transaction_type'] ?? json['transactionType'] ?? json['type'],
    );
    final rawDebit = json['debit'] ?? json['debit_amount'];
    final rawCredit = json['credit'] ?? json['credit_amount'];
    double? debitVal = rawDebit != null ? _sToDouble(rawDebit) : null;
    double? creditVal = rawCredit != null ? _sToDouble(rawCredit) : null;

    if (debitVal == null && creditVal == null && json['amount'] != null) {
      final amt = _sToDouble(json['amount']);
      final lowerType = typeStr.toLowerCase();
      if (lowerType.contains('pay') ||
          lowerType.contains('credit') ||
          lowerType.contains('return')) {
        creditVal = amt;
      } else {
        debitVal = amt;
      }
    }

    final ref = _sToStr(
      json['reference_number'] ??
          json['referenceNumber'] ??
          json['invoice_number'] ??
          json['purchase_number'],
    );
    final desc = _sToStr(
      json['description'] ?? json['notes'] ?? json['particulars'] ?? json['title'],
      ref.isNotEmpty ? ref : 'Transaction',
    );

    return SupplierLedgerEntryModel(
      id: _sToStr(json['id'] ?? json['_id'] ?? json['transaction_id']),
      date: _sToStr(json['transaction_date'] ?? json['date'] ?? json['created_at']).split('T').first,
      description: ref.isNotEmpty && !desc.contains(ref) ? '$desc ($ref)' : desc,
      referenceNumber: ref,
      transactionType: typeStr,
      debit: (debitVal != null && debitVal > 0) ? debitVal : null,
      credit: (creditVal != null && creditVal > 0) ? creditVal : null,
      runningBalance: _sToDouble(
        json['running_balance'] ?? json['runningBalance'] ?? json['balance'],
      ),
      status: _sToStr(json['status']),
    );
  }
}

class SupplierLedgerResponse {
  final String supplierId;
  final double openingBalance;
  final double closingBalance;
  final List<SupplierLedgerEntryModel> entries;

  const SupplierLedgerResponse({
    required this.supplierId,
    this.openingBalance = 0.0,
    this.closingBalance = 0.0,
    this.entries = const [],
  });
}

class SupplierPurchaseRecord {
  final String id;
  final String supplierId;
  final String supplierName;
  final String purchaseNumber;
  final String dueDate;
  final double grandTotal;
  final double paidAmount;
  final String status;

  const SupplierPurchaseRecord({
    required this.id,
    this.supplierId = '',
    this.supplierName = '',
    this.purchaseNumber = '',
    this.dueDate = '',
    this.grandTotal = 0.0,
    this.paidAmount = 0.0,
    this.status = '',
  });

  bool get isCancelled {
    final s = status.toUpperCase();
    return s.contains('CANCEL') || s.contains('REJECT') || s.contains('DELETED');
  }

  double get outstandingAmount =>
      (grandTotal - paidAmount) > 0 ? (grandTotal - paidAmount) : 0.0;

  factory SupplierPurchaseRecord.fromJson(Map<String, dynamic> json) {
    final supplierObj = json['supplier'] is Map
        ? Map<String, dynamic>.from(json['supplier'] as Map)
        : const <String, dynamic>{};
    return SupplierPurchaseRecord(
      id: _sToStr(json['id'] ?? json['_id']),
      supplierId: _sToStr(json['supplier_id'] ?? json['supplierId'] ?? supplierObj['id']),
      supplierName: _sToStr(
        json['supplier_name'] ?? json['supplierName'] ?? supplierObj['name'],
      ),
      purchaseNumber: _sToStr(
        json['purchase_number'] ?? json['purchaseNumber'] ?? json['po_number'],
      ),
      dueDate: _sToStr(json['due_date'] ?? json['dueDate']).split('T').first,
      grandTotal: _sToDouble(
        json['grand_total'] ?? json['grandTotal'] ?? json['total_amount'] ?? json['total'],
      ),
      paidAmount: _sToDouble(
        json['paid_amount'] ?? json['paidAmount'] ?? json['advance_amount'],
      ),
      status: _sToStr(json['status'] ?? json['order_status']),
    );
  }
}

class SupplierChatMessageModel {
  final String id;
  final String sender;
  final String message;
  final String timestamp;
  final bool isOwn;

  const SupplierChatMessageModel({
    this.id = '',
    this.sender = '',
    required this.message,
    this.timestamp = '',
    this.isOwn = false,
  });

  factory SupplierChatMessageModel.fromJson(Map<String, dynamic> json) {
    return SupplierChatMessageModel(
      id: _sToStr(json['id'] ?? json['_id']),
      sender: _sToStr(json['sender_name'] ?? json['sender'] ?? json['from']),
      message: _sToStr(json['message'] ?? json['text'] ?? json['content']),
      timestamp: _sToStr(json['created_at'] ?? json['timestamp'] ?? json['sent_at']),
      isOwn: _sToBool(json['is_own'] ?? json['isOwn'] ?? json['from_me']),
    );
  }
}

class GstinVerificationResult {
  final bool isValid;
  final String legalName;
  final String tradeName;
  final String status;
  final String state;
  final String address;
  final String message;

  const GstinVerificationResult({
    required this.isValid,
    this.legalName = '',
    this.tradeName = '',
    this.status = '',
    this.state = '',
    this.address = '',
    this.message = '',
  });

  factory GstinVerificationResult.fromJson(Map<String, dynamic> json) {
    final valid = _sToBool(
      json['valid'] ?? json['isValid'] ?? json['verified'],
      _sToStr(json['status']).toUpperCase() == 'ACTIVE',
    );
    return GstinVerificationResult(
      isValid: valid,
      legalName: _sToStr(json['legal_name'] ?? json['legalName'] ?? json['lgnm']),
      tradeName: _sToStr(json['trade_name'] ?? json['tradeName'] ?? json['tradeNam']),
      status: _sToStr(json['status'] ?? json['sts'], valid ? 'Active' : 'Unknown'),
      state: _sToStr(json['state'] ?? json['state_name']),
      address: _sToStr(json['address'] ?? json['pradr']),
      message: _sToStr(json['message']),
    );
  }
}

class SupplierImportResult {
  final int importedCount;
  final int failedCount;
  final int duplicateCount;
  final List<String> errors;
  final String message;

  const SupplierImportResult({
    this.importedCount = 0,
    this.failedCount = 0,
    this.duplicateCount = 0,
    this.errors = const [],
    this.message = '',
  });

  factory SupplierImportResult.fromJson(dynamic raw) {
    if (raw is! Map) {
      return const SupplierImportResult(message: 'Import request processed.');
    }
    final map = Map<String, dynamic>.from(raw);
    final rawErrors = map['errors'] ?? map['failedRows'] ?? map['rowErrors'];
    final errs = rawErrors is List
        ? rawErrors.map((e) => e.toString()).toList()
        : const <String>[];
    return SupplierImportResult(
      importedCount: _sToInt(map['imported'] ?? map['importedCount'] ?? map['created']),
      failedCount: _sToInt(map['failed'] ?? map['failedCount'], errs.length),
      duplicateCount: _sToInt(map['duplicates'] ?? map['duplicateCount'] ?? map['skipped']),
      errors: errs,
      message: _sToStr(map['message'], 'Import completed.'),
    );
  }
}

class SupplierReminderLogEntry {
  final String supplierId;
  final String supplierName;
  final String channel;
  final String status;
  final String timestamp;
  final double balanceAmount;
  final String message;

  const SupplierReminderLogEntry({
    required this.supplierId,
    required this.supplierName,
    required this.channel,
    required this.status,
    required this.timestamp,
    required this.balanceAmount,
    required this.message,
  });
}

class SupplierAgingSummary {
  final double bucket0To30;
  final double bucket31To60;
  final double bucket61Plus;

  const SupplierAgingSummary({
    this.bucket0To30 = 0.0,
    this.bucket31To60 = 0.0,
    this.bucket61Plus = 0.0,
  });

  double get totalOverdue => bucket0To30 + bucket31To60 + bucket61Plus;
}

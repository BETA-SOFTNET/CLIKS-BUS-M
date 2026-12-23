import 'package:flutter/material.dart';

double _toDouble(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().replaceAll(',', '').trim()) ?? fallback;
}

int _toInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().replaceAll(',', '').trim()) ?? fallback;
}

String _toStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString().trim();
}

DateTime? _toDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  final s = value.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

/// Formats numbers in Indian numbering system (`₹1,23,456` or `₹1,23,456.78`).
String formatInr(double amount, {int decimals = 0}) {
  final isNeg = amount < 0;
  final absVal = amount.abs();
  final fixed = absVal.toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final intPart = parts[0];
  final decPart = parts.length > 1 ? '.${parts[1]}' : '';

  String formattedInt;
  if (intPart.length <= 3) {
    formattedInt = intPart;
  } else {
    final lastThree = intPart.substring(intPart.length - 3);
    var rest = intPart.substring(0, intPart.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) {
      groups.insert(0, rest);
    }
    formattedInt = '${groups.join(',')},$lastThree';
  }

  return '${isNeg ? '-' : ''}₹$formattedInt$decPart';
}

String formatDisplayDate(DateTime? dt, {String fallback = '—'}) {
  if (dt == null) return fallback;
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final y = dt.year.toString();
  return '$d/$m/$y';
}

String formatIsoDate(DateTime dt) {
  final y = dt.year.toString();
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String _csvEscape(String value) {
  final clean = value.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
  if (clean.contains(',') || clean.contains('"')) {
    return '"${clean.replaceAll('"', '""')}"';
  }
  return clean;
}

String buildCustomersCsv(List<CustomerModel> customers) {
  final buffer = StringBuffer();
  buffer.writeln(
    'Customer ID,Code,Name,Business / Shop,Type,Phone,Email,GSTIN,PAN,Tax Type,Place of Supply,Credit Limit,Outstanding,Advance,Loyalty Points,Status',
  );
  for (final c in customers) {
    buffer.writeln([
      _csvEscape(c.id),
      _csvEscape(c.code ?? ''),
      _csvEscape(c.name),
      _csvEscape(c.businessName),
      _csvEscape(c.customerType),
      _csvEscape(c.phone ?? ''),
      _csvEscape(c.email),
      _csvEscape(c.gstin),
      _csvEscape(c.panNumber),
      _csvEscape(c.taxType),
      _csvEscape(c.placeOfSupply),
      c.creditLimit.toStringAsFixed(2),
      c.outstanding.toStringAsFixed(2),
      c.advance.toStringAsFixed(2),
      c.loyaltyPoints.toString(),
      _csvEscape(c.statusLabel),
    ].join(','));
  }
  return buffer.toString();
}

@immutable
class CustomerModel {
  final String id;
  final String? code;
  final String name;
  final String businessName;
  final String customerType;
  final String? phone;
  final String? alternatePhone;
  final String email;
  final String website;
  final String gstin;
  final String panNumber;
  final String taxType;
  final String placeOfSupply;
  final String billingAddress;
  final String shippingAddress;
  final double openingBalance;
  final double creditLimit;
  final int dueDays;
  final String preferredReminder;
  final String status;
  final String? connectionRequest;
  final double outstanding;
  final double advance;
  final double totalInvoiced;
  final double totalPaid;
  final int loyaltyPoints;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CustomerModel({
    required this.id,
    this.code,
    required this.name,
    this.businessName = '',
    this.customerType = 'Retail',
    this.phone,
    this.alternatePhone,
    this.email = '',
    this.website = '',
    this.gstin = '',
    this.panNumber = '',
    this.taxType = 'Unregistered',
    this.placeOfSupply = '',
    this.billingAddress = '',
    this.shippingAddress = '',
    this.openingBalance = 0.0,
    this.creditLimit = 0.0,
    this.dueDays = 30,
    this.preferredReminder = 'WhatsApp',
    this.status = 'Active',
    this.connectionRequest,
    this.outstanding = 0.0,
    this.advance = 0.0,
    this.totalInvoiced = 0.0,
    this.totalPaid = 0.0,
    this.loyaltyPoints = 0,
    this.createdAt,
    this.updatedAt,
  });

  factory CustomerModel.fromJson(Map<String, dynamic> json) {
    final id = _toStr(json['id'] ?? json['_id'] ?? json['customer_id']);
    final name = _toStr(
      json['name'] ?? json['customer_name'] ?? json['full_name'],
      'Unnamed Customer',
    );
    final businessName = _toStr(
      json['business_name'] ??
          json['company'] ??
          json['shop_name'] ??
          json['company_name'] ??
          json['business'] ??
          json['customer_type'],
    );
    final phone = _toStr(
      json['phone'] ??
          json['phone_number'] ??
          json['mobile'] ??
          json['contact_number'],
    );
    final altPhone = _toStr(json['alternate_phone'] ?? json['alt_phone']);
    final email = _toStr(json['email']);
    final gstin = _toStr(json['gstin'] ?? json['gst_number']);
    final pan = _toStr(json['pan_number'] ?? json['pan']);
    final taxType = _toStr(
      json['tax_type'] ?? (gstin.isNotEmpty ? 'Registered Business' : 'Unregistered'),
    );
    final rawOutstanding = json.containsKey('outstanding_balance')
        ? _toDouble(json['outstanding_balance'])
        : json.containsKey('due_balance')
            ? _toDouble(json['due_balance'])
            : json.containsKey('credit_held')
                ? _toDouble(json['credit_held'])
                : json.containsKey('current_credit')
                    ? _toDouble(json['current_credit'])
                    : json.containsKey('credit_balance')
                        ? _toDouble(json['credit_balance'])
                        : json.containsKey('outstanding')
                            ? _toDouble(json['outstanding'])
                            : json.containsKey('balance')
                                ? _toDouble(json['balance'])
                                : _toDouble(json['due_amount']);
    final rawAdvance = json.containsKey('advance_balance')
        ? _toDouble(json['advance_balance'])
        : json.containsKey('store_credit')
            ? _toDouble(json['store_credit'])
            : json.containsKey('advance')
                ? _toDouble(json['advance'])
                : (rawOutstanding < 0 ? rawOutstanding.abs() : 0.0);
    final normalizedOutstanding = rawOutstanding > 0 ? rawOutstanding : 0.0;

    final rawStatus = _toStr(
      json['status'] ?? json['account_status'] ?? json['connection_status'],
      'Active',
    );

    return CustomerModel(
      id: id,
      code: _toStr(json['customer_code'] ?? json['code']).isEmpty
          ? null
          : _toStr(json['customer_code'] ?? json['code']),
      name: name,
      businessName: businessName.isEmpty ? 'Personal' : businessName,
      customerType: _toStr(
        json['customer_type'] ?? json['type'] ?? json['group'],
        'Retail',
      ),
      phone: phone.isEmpty ? null : phone,
      alternatePhone: altPhone.isEmpty ? null : altPhone,
      email: email,
      website: _toStr(json['website']),
      gstin: gstin.isEmpty ? 'Unregistered' : gstin,
      panNumber: pan,
      taxType: taxType,
      placeOfSupply: _toStr(json['place_of_supply'] ?? json['state']),
      billingAddress: _toStr(json['billing_address'] ?? json['address']),
      shippingAddress: _toStr(json['shipping_address'] ?? json['address']),
      openingBalance: _toDouble(json['opening_balance']),
      creditLimit: _toDouble(json['credit_limit']),
      dueDays: _toInt(json['due_days'] ?? json['credit_days'], 30),
      preferredReminder: _toStr(
        json['preferred_reminder'] ?? json['preferred_contact'],
        'WhatsApp',
      ),
      status: rawStatus,
      connectionRequest: _toStr(
        json['connection_request'] ?? json['connection_type'],
      ).isEmpty
          ? null
          : _toStr(json['connection_request'] ?? json['connection_type']),
      outstanding: normalizedOutstanding,
      advance: rawAdvance,
      totalInvoiced: _toDouble(
        json['total_invoiced'] ??
            json['total_sales'] ??
            json['total_spent'] ??
            json['lifetime_spend'],
      ),
      totalPaid: _toDouble(json['total_paid'] ?? json['paid_amount']),
      loyaltyPoints: _toInt(
        json['loyalty_points'] ?? json['points'] ?? json['points_balance'],
      ),
      createdAt: _toDate(json['created_at']),
      updatedAt: _toDate(json['updated_at']),
    );
  }

  CustomerModel copyWith({
    String? id,
    String? code,
    String? name,
    String? businessName,
    String? customerType,
    String? phone,
    String? alternatePhone,
    String? email,
    String? website,
    String? gstin,
    String? panNumber,
    String? taxType,
    String? placeOfSupply,
    String? billingAddress,
    String? shippingAddress,
    double? openingBalance,
    double? creditLimit,
    int? dueDays,
    String? preferredReminder,
    String? status,
    String? connectionRequest,
    double? outstanding,
    double? advance,
    double? totalInvoiced,
    double? totalPaid,
    int? loyaltyPoints,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CustomerModel(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      businessName: businessName ?? this.businessName,
      customerType: customerType ?? this.customerType,
      phone: phone ?? this.phone,
      alternatePhone: alternatePhone ?? this.alternatePhone,
      email: email ?? this.email,
      website: website ?? this.website,
      gstin: gstin ?? this.gstin,
      panNumber: panNumber ?? this.panNumber,
      taxType: taxType ?? this.taxType,
      placeOfSupply: placeOfSupply ?? this.placeOfSupply,
      billingAddress: billingAddress ?? this.billingAddress,
      shippingAddress: shippingAddress ?? this.shippingAddress,
      openingBalance: openingBalance ?? this.openingBalance,
      creditLimit: creditLimit ?? this.creditLimit,
      dueDays: dueDays ?? this.dueDays,
      preferredReminder: preferredReminder ?? this.preferredReminder,
      status: status ?? this.status,
      connectionRequest: connectionRequest ?? this.connectionRequest,
      outstanding: outstanding ?? this.outstanding,
      advance: advance ?? this.advance,
      totalInvoiced: totalInvoiced ?? this.totalInvoiced,
      totalPaid: totalPaid ?? this.totalPaid,
      loyaltyPoints: loyaltyPoints ?? this.loyaltyPoints,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  String get avatarLetter =>
      name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'C';

  String get statusLabel {
    final s = status.trim().toLowerCase();
    if (s == 'connected' || s == 'active') return 'Active';
    if (s.contains('pending')) return 'Pending';
    if (s.contains('inactive') || s.contains('blocked')) return 'Inactive';
    return status;
  }

  bool get isActiveStatus {
    final s = status.trim().toLowerCase();
    return s == 'active' || s == 'connected' || s.isEmpty;
  }

  Color get statusBg {
    final s = status.trim().toLowerCase();
    if (s.contains('pending')) return const Color(0xFFFEF3C7);
    if (s.contains('inactive') || s.contains('blocked')) {
      return const Color(0xFFFEE2E2);
    }
    return const Color(0xFFDCFCE7);
  }

  Color get statusFg {
    final s = status.trim().toLowerCase();
    if (s.contains('pending')) return const Color(0xFFD97706);
    if (s.contains('inactive') || s.contains('blocked')) {
      return const Color(0xFFDC2626);
    }
    return const Color(0xFF15803D);
  }

  Color get avatarBg {
    final codeUnit = avatarLetter.codeUnitAt(0);
    const palettes = [
      Color(0xFFDCFCE7),
      Color(0xFFE0E7FF),
      Color(0xFFF3E8FF),
      Color(0xFFFEF3C7),
      Color(0xFFE0F2FE),
    ];
    return palettes[codeUnit % palettes.length];
  }

  Color get avatarFg {
    final codeUnit = avatarLetter.codeUnitAt(0);
    const palettes = [
      Color(0xFF15803D),
      Color(0xFF4338CA),
      Color(0xFF7C3AED),
      Color(0xFFD97706),
      Color(0xFF0284C7),
    ];
    return palettes[codeUnit % palettes.length];
  }
}

@immutable
class PaginatedCustomersResult {
  final List<CustomerModel> customers;
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const PaginatedCustomersResult({
    required this.customers,
    this.page = 1,
    this.limit = 50,
    this.total = 0,
    this.totalPages = 1,
  });
}

@immutable
class CustomerLedgerEntryModel {
  final String id;
  final DateTime? date;
  final String type;
  final String reference;
  final String description;
  final double debit;
  final double credit;
  final double runningBalance;
  final String paymentMode;
  final String notes;

  const CustomerLedgerEntryModel({
    required this.id,
    this.date,
    required this.type,
    this.reference = '',
    this.description = '',
    this.debit = 0.0,
    this.credit = 0.0,
    this.runningBalance = 0.0,
    this.paymentMode = '',
    this.notes = '',
  });

  factory CustomerLedgerEntryModel.fromJson(Map<String, dynamic> json) {
    final amount = _toDouble(json['amount']);
    final rawType = _toStr(
      json['transaction_type'] ?? json['type'] ?? json['entry_type'],
      'ENTRY',
    ).toUpperCase();
    var debit = _toDouble(json['debit'] ?? json['debit_amount']);
    var credit = _toDouble(json['credit'] ?? json['credit_amount']);
    if (debit == 0 && credit == 0 && amount > 0) {
      if (rawType.contains('PAY') ||
          rawType.contains('CREDIT') ||
          rawType.contains('RECEIPT')) {
        credit = amount;
      } else {
        debit = amount;
      }
    }

    return CustomerLedgerEntryModel(
      id: _toStr(json['id'] ?? json['_id']),
      date: _toDate(json['date'] ?? json['transaction_date'] ?? json['created_at']),
      type: rawType,
      reference: _toStr(
        json['reference'] ??
            json['reference_number'] ??
            json['invoice_number'] ??
            json['ref_no'],
      ),
      description: _toStr(
        json['description'] ?? json['details'] ?? json['particulars'] ?? json['notes'],
      ),
      debit: debit,
      credit: credit,
      runningBalance: _toDouble(
        json['running_balance'] ?? json['balance'] ?? json['closing_balance'],
      ),
      paymentMode: _toStr(json['payment_mode'] ?? json['mode']),
      notes: _toStr(json['notes'] ?? json['remarks']),
    );
  }
}

@immutable
class CustomerLedgerModel {
  final String customerId;
  final double openingBalance;
  final double totalDebit;
  final double totalCredit;
  final double netOutstanding;
  final List<CustomerLedgerEntryModel> entries;

  const CustomerLedgerModel({
    required this.customerId,
    this.openingBalance = 0.0,
    this.totalDebit = 0.0,
    this.totalCredit = 0.0,
    this.netOutstanding = 0.0,
    this.entries = const [],
  });

  factory CustomerLedgerModel.fromJson(
    String customerId,
    dynamic rawData,
  ) {
    if (rawData is List) {
      final entries = rawData
          .whereType<Map>()
          .map((e) => CustomerLedgerEntryModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final totalDebit = entries.fold<double>(0.0, (s, e) => s + e.debit);
      final totalCredit = entries.fold<double>(0.0, (s, e) => s + e.credit);
      final net = entries.isNotEmpty
          ? entries.last.runningBalance
          : (totalDebit - totalCredit);
      return CustomerLedgerModel(
        customerId: customerId,
        openingBalance: 0.0,
        totalDebit: totalDebit,
        totalCredit: totalCredit,
        netOutstanding: net,
        entries: entries,
      );
    }

    if (rawData is Map) {
      final map = Map<String, dynamic>.from(rawData);
      final summary = map['summary'] is Map
          ? Map<String, dynamic>.from(map['summary'] as Map)
          : <String, dynamic>{};
      final cust = map['customer'] is Map
          ? Map<String, dynamic>.from(map['customer'] as Map)
          : <String, dynamic>{};
      final rawList = (map['entries'] ??
              map['ledger'] ??
              map['transactions'] ??
              map['items'] ??
              []) as dynamic;
      final entries = rawList is List
          ? rawList
              .whereType<Map>()
              .map((e) => CustomerLedgerEntryModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : <CustomerLedgerEntryModel>[];

      final opening = _toDouble(
        map['opening_balance'] ??
            map['openingBalance'] ??
            summary['opening_balance'] ??
            summary['openingBalance'] ??
            cust['opening_balance'] ??
            cust['openingBalance'],
      );
      final totalDebit = map.containsKey('total_debit') ||
              map.containsKey('total_credit_given') ||
              map.containsKey('totalDebit') ||
              summary.containsKey('total_debit') ||
              summary.containsKey('total_credit_given')
          ? _toDouble(
              map['total_debit'] ??
                  map['total_credit_given'] ??
                  map['totalDebit'] ??
                  summary['total_debit'] ??
                  summary['total_credit_given'],
            )
          : entries.fold<double>(0.0, (s, e) => s + e.debit);
      final totalCredit = map.containsKey('total_credit') ||
              map.containsKey('total_paid') ||
              map.containsKey('totalCredit') ||
              summary.containsKey('total_credit') ||
              summary.containsKey('total_paid')
          ? _toDouble(
              map['total_credit'] ??
                  map['total_paid'] ??
                  map['totalCredit'] ??
                  summary['total_credit'] ??
                  summary['total_paid'],
            )
          : entries.fold<double>(0.0, (s, e) => s + e.credit);
      final net = map.containsKey('net_outstanding') ||
              map.containsKey('closing_balance') ||
              map.containsKey('netOutstanding') ||
              summary.containsKey('net_outstanding') ||
              summary.containsKey('closing_balance')
          ? _toDouble(
              map['net_outstanding'] ??
                  map['closing_balance'] ??
                  map['netOutstanding'] ??
                  summary['net_outstanding'] ??
                  summary['closing_balance'],
            )
          : (opening + totalDebit - totalCredit);

      return CustomerLedgerModel(
        customerId: customerId,
        openingBalance: opening,
        totalDebit: totalDebit,
        totalCredit: totalCredit,
        netOutstanding: net,
        entries: entries,
      );
    }

    return CustomerLedgerModel(customerId: customerId);
  }
}

@immutable
class GstinVerificationModel {
  final String gstin;
  final String legalName;
  final String tradeName;
  final String status;
  final String taxpayerType;
  final String stateJurisdiction;
  final String address;
  final String registrationDate;

  const GstinVerificationModel({
    required this.gstin,
    this.legalName = '',
    this.tradeName = '',
    this.status = '',
    this.taxpayerType = '',
    this.stateJurisdiction = '',
    this.address = '',
    this.registrationDate = '',
  });

  bool get isActive =>
      status.trim().toLowerCase() == 'active';

  factory GstinVerificationModel.fromJson(
    String requestedGstin,
    Map<String, dynamic> json,
  ) {
    final status = _toStr(
      json['sts'] ?? json['status'] ?? json['gstin_status'],
      'Unknown',
    );
    return GstinVerificationModel(
      gstin: _toStr(json['gstin'], requestedGstin),
      legalName: _toStr(json['lgnm'] ?? json['legal_name'] ?? json['legalName']),
      tradeName: _toStr(json['tradeNam'] ?? json['trade_name'] ?? json['tradeName']),
      status: status,
      taxpayerType: _toStr(json['dty'] ?? json['taxpayer_type']),
      stateJurisdiction: _toStr(json['stj'] ?? json['state'] ?? json['place_of_supply']),
      address: _toStr(json['adr'] ?? json['address']),
      registrationDate: _toStr(json['rgdt'] ?? json['registration_date']),
    );
  }
}

@immutable
class CustomerInvoiceSummaryModel {
  final String id;
  final String invoiceNumber;
  final String customerId;
  final String customerName;
  final DateTime? date;
  final DateTime? dueDate;
  final double totalAmount;
  final double paidAmount;
  final double dueAmount;
  final String status;
  final String itemsSummary;

  const CustomerInvoiceSummaryModel({
    required this.id,
    required this.invoiceNumber,
    required this.customerId,
    required this.customerName,
    this.date,
    this.dueDate,
    this.totalAmount = 0.0,
    this.paidAmount = 0.0,
    this.dueAmount = 0.0,
    this.status = '',
    this.itemsSummary = '',
  });

  factory CustomerInvoiceSummaryModel.fromJson(Map<String, dynamic> json) {
    final total = _toDouble(
      json['total_amount'] ?? json['grand_total'] ?? json['total'],
    );
    final paid = _toDouble(json['paid_amount'] ?? json['amount_paid']);
    final due = json.containsKey('balance_due') ||
            json.containsKey('due_amount') ||
            json.containsKey('outstanding_amount')
        ? _toDouble(
            json['balance_due'] ??
                json['due_amount'] ??
                json['outstanding_amount'],
          )
        : (total - paid).clamp(0.0, double.infinity);

    final rawItems = json['items'];
    var itemsSummary = _toStr(json['items_summary']);
    if (itemsSummary.isEmpty && rawItems is List && rawItems.isNotEmpty) {
      final names = rawItems
          .whereType<Map>()
          .map((e) => _toStr(e['name'] ?? e['product_name'] ?? e['item_name']))
          .where((n) => n.isNotEmpty)
          .toList();
      itemsSummary = names.isNotEmpty
          ? '${names.take(2).join(', ')}${names.length > 2 ? ' +${names.length - 2}' : ''}'
          : '${rawItems.length} item(s)';
    }

    return CustomerInvoiceSummaryModel(
      id: _toStr(json['id'] ?? json['_id']),
      invoiceNumber: _toStr(
        json['invoice_number'] ?? json['invoice_no'] ?? json['bill_number'],
      ),
      customerId: _toStr(
        json['customer_id'] ??
            (json['customer'] is Map ? json['customer']['id'] : ''),
      ),
      customerName: _toStr(
        json['customer_name'] ??
            (json['customer'] is Map ? json['customer']['name'] : ''),
      ),
      date: _toDate(json['invoice_date'] ?? json['date'] ?? json['created_at']),
      dueDate: _toDate(json['due_date']),
      totalAmount: total,
      paidAmount: paid,
      dueAmount: due,
      status: _toStr(json['status'] ?? json['payment_status']),
      itemsSummary: itemsSummary.isEmpty ? 'Invoice Items' : itemsSummary,
    );
  }
}

@immutable
class CustomerContributionItem {
  final String customerId;
  final String customerName;
  final double totalSales;
  final double shareRatio;

  const CustomerContributionItem({
    required this.customerId,
    required this.customerName,
    required this.totalSales,
    required this.shareRatio,
  });
}

@immutable
class CustomerAgingReportModel {
  final double bucket0To15;
  final double bucket16To30;
  final double bucket31Plus;
  final double totalInvoiced;
  final double totalCollected;
  final double collectionEfficiencyPct;
  final List<CustomerModel> overdueCustomers;
  final List<CustomerContributionItem> topContributors;

  const CustomerAgingReportModel({
    this.bucket0To15 = 0.0,
    this.bucket16To30 = 0.0,
    this.bucket31Plus = 0.0,
    this.totalInvoiced = 0.0,
    this.totalCollected = 0.0,
    this.collectionEfficiencyPct = 0.0,
    this.overdueCustomers = const [],
    this.topContributors = const [],
  });
}

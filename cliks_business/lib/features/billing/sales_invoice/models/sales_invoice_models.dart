import 'package:flutter/foundation.dart';

/// Extracts a list of JSON maps from heterogeneous backend responses.
List<Map<String, dynamic>> extractInvoiceJsonList(dynamic payload) {
  if (payload == null) return const [];
  if (payload is List) {
    return payload
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
  if (payload is Map) {
    final map = Map<String, dynamic>.from(payload);
    const keys = [
      'invoices',
      'payments',
      'returns',
      'customers',
      'products',
      'inventory',
      'warehouses',
      'challans',
      'items',
      'rows',
      'records',
      'results',
      'data',
    ];
    for (final k in keys) {
      final candidate = map[k];
      if (candidate is List) {
        return candidate
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      if (candidate is Map) {
        final nested = extractInvoiceJsonList(candidate);
        if (nested.isNotEmpty) return nested;
      }
    }
  }
  return const [];
}

double _numVal(dynamic v, [double fallback = 0.0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  final cleaned = v.toString().replaceAll(',', '').replaceAll('₹', '').trim();
  if (cleaned.isEmpty) return fallback;
  return double.tryParse(cleaned) ?? fallback;
}

String _strVal(Map<String, dynamic> map, List<String> keys, [String fallback = '']) {
  for (final k in keys) {
    final v = map[k];
    if (v != null) {
      final s = v.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
    }
  }
  return fallback;
}

DateTime? _dateVal(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  if (s.isEmpty || s.toLowerCase() == 'null') return null;
  return DateTime.tryParse(s);
}

String _expandScientificToIntDigits(double absVal) {
  // absVal >= 1e18 may render with 'e+' in Dart; expand deterministically.
  final expStr = absVal.toString().toLowerCase();
  if (!expStr.contains('e')) {
    return absVal.truncateToDouble().toStringAsFixed(0).split('.').first;
  }
  final parts = expStr.split('e');
  final mantissaParts = parts[0].split('.');
  final whole = mantissaParts[0];
  final frac = mantissaParts.length > 1 ? mantissaParts[1] : '';
  final exp = int.tryParse(parts[1].replaceFirst('+', '')) ?? 0;
  final digits = '$whole$frac';
  if (exp <= frac.length) {
    final cutoff = whole.length + exp;
    return cutoff <= 0 ? '0' : digits.substring(0, cutoff.clamp(0, digits.length));
  }
  final zerosNeeded = exp - frac.length;
  return '$digits${'0' * zerosNeeded}';
}

String formatIndianCurrency(double amount, {bool forceDecimals = false}) {
  if (amount.isNaN || amount.isInfinite) return '₹0';
  final negative = amount < 0;
  final absVal = amount.abs();
  String intPart;
  String decPart = '';
  if (absVal >= 1e18) {
    intPart = _expandScientificToIntDigits(absVal);
  } else {
    final hasDecimals =
        forceDecimals || (absVal - absVal.truncateToDouble()).abs() >= 0.005;
    final fixed = hasDecimals ? absVal.toStringAsFixed(2) : absVal.toStringAsFixed(0);
    final parts = fixed.split('.');
    intPart = parts[0];
    if (parts.length > 1) decPart = '.${parts[1]}';
  }
  String formattedInt;
  if (intPart.length <= 3) {
    formattedInt = intPart;
  } else {
    final last3 = intPart.substring(intPart.length - 3);
    var rest = intPart.substring(0, intPart.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    formattedInt = '${groups.join(',')},$last3';
  }
  return '${negative ? '-' : ''}₹$formattedInt$decPart';
}

String formatDateDisplay(DateTime? d, [String fallback = '—']) {
  if (d != null) {
    return '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
  }
  return fallback.trim().isEmpty ? '—' : fallback.trim();
}

String formatIsoDate(DateTime d) {
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

@immutable
class InvoiceTaxComputation {
  final double taxableValue;
  final double discountAmount;
  final double gstAmount;
  final double cgst;
  final double sgst;
  final double igst;
  final double total;

  const InvoiceTaxComputation({
    required this.taxableValue,
    required this.discountAmount,
    required this.gstAmount,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.total,
  });
}

/// Computes tax-exclusive or tax-inclusive line GST with intra-state (CGST+SGST)
/// vs inter-state (IGST) breakdown.
InvoiceTaxComputation computeInvoiceLineTax({
  required double qty,
  required double rate,
  double discountPercent = 0.0,
  required double gstRate,
  bool isTaxInclusive = false,
  bool isInterState = false,
}) {
  final safeQty = qty < 0 ? 0.0 : qty;
  final safeRate = rate < 0 ? 0.0 : rate;
  final safeDiscPct = discountPercent.clamp(0.0, 100.0);
  final safeGst = gstRate < 0 ? 0.0 : gstRate;

  final gross = safeQty * safeRate;
  final discountAmt = gross * (safeDiscPct / 100.0);
  final net = (gross - discountAmt).clamp(0.0, double.infinity);

  late final double taxable;
  late final double gstAmt;
  late final double total;

  if (isTaxInclusive && safeGst > 0) {
    taxable = net / (1.0 + (safeGst / 100.0));
    gstAmt = net - taxable;
    total = net;
  } else {
    taxable = net;
    gstAmt = taxable * (safeGst / 100.0);
    total = taxable + gstAmt;
  }

  final cgst = isInterState ? 0.0 : gstAmt / 2.0;
  final sgst = isInterState ? 0.0 : gstAmt / 2.0;
  final igst = isInterState ? gstAmt : 0.0;

  return InvoiceTaxComputation(
    taxableValue: double.parse(taxable.toStringAsFixed(2)),
    discountAmount: double.parse(discountAmt.toStringAsFixed(2)),
    gstAmount: double.parse(gstAmt.toStringAsFixed(2)),
    cgst: double.parse(cgst.toStringAsFixed(2)),
    sgst: double.parse(sgst.toStringAsFixed(2)),
    igst: double.parse(igst.toStringAsFixed(2)),
    total: double.parse(total.toStringAsFixed(2)),
  );
}

@immutable
class SalesInvoiceItemModel {
  final String? productId;
  final String name;
  final String warrantyPeriod;
  final String serialNumber;
  final String hsnCode;
  final double qty;
  final String unit;
  final double rate;
  final double discount;
  final double gstRate;
  final double cgst;
  final double sgst;
  final double igst;
  final double total;

  const SalesInvoiceItemModel({
    this.productId,
    required this.name,
    this.warrantyPeriod = '',
    this.serialNumber = '',
    this.hsnCode = '',
    required this.qty,
    this.unit = 'Pcs',
    required this.rate,
    this.discount = 0.0,
    this.gstRate = 18.0,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.total,
  });

  factory SalesInvoiceItemModel.calculated({
    String? productId,
    required String name,
    String hsnCode = '',
    required double qty,
    String unit = 'Pcs',
    required double rate,
    double discountPercent = 0.0,
    double gstRate = 18.0,
    bool isTaxInclusive = false,
    bool isInterState = false,
  }) {
    final tax = computeInvoiceLineTax(
      qty: qty,
      rate: rate,
      discountPercent: discountPercent,
      gstRate: gstRate,
      isTaxInclusive: isTaxInclusive,
      isInterState: isInterState,
    );
    return SalesInvoiceItemModel(
      productId: productId,
      name: name,
      hsnCode: hsnCode,
      qty: qty,
      unit: unit,
      rate: rate,
      discount: tax.discountAmount,
      gstRate: gstRate,
      cgst: tax.cgst,
      sgst: tax.sgst,
      igst: tax.igst,
      total: tax.total,
    );
  }

  factory SalesInvoiceItemModel.fromJson(Map<String, dynamic> json) {
    final pId = _strVal(json, ['product_id', 'productId', 'item_id']);
    final qty = _numVal(json['qty'] ?? json['quantity']);
    final rate = _numVal(json['rate'] ?? json['price'] ?? json['unit_price'], 0.0);
    final gst = _numVal(json['gst_percentage'] ?? json['gst_rate'] ?? json['gstRate'] ?? json['tax_rate']);
    final disc = _numVal(json['discount'], 0.0);
    final cgst = _numVal(json['cgst'], 0.0);
    final sgst = _numVal(json['sgst'], 0.0);
    final igst = _numVal(json['igst'], 0.0);
    final fallbackTotal = (qty * rate - disc) + cgst + sgst + igst;
    final total = json['total'] != null
        ? _numVal(json['total'], fallbackTotal)
        : fallbackTotal;

    return SalesInvoiceItemModel(
      productId: pId.isEmpty ? null : pId,
      serialNumber: _strVal(json, ['serial_number', 'serialNumber', 'imei']),
      warrantyPeriod: _strVal(json, ['warranty_period', 'warrantyPeriod']),
      name: _strVal(json, ['name', 'product_name', 'description', 'title'], 'Item'),
      hsnCode: _strVal(json, ['hsn_code', 'hsn', 'sac']),
      qty: qty <= 0 ? 1.0 : qty,
      unit: _strVal(json, ['unit', 'uom'], 'Pcs'),
      rate: rate,
      discount: disc,
      gstRate: gst,
      cgst: cgst,
      sgst: sgst,
      igst: igst,
      total: total,
    );
  }

  Map<String, dynamic> toApiJson() {
    final parsedId = productId != null ? int.tryParse(productId!) : null;
    return {
      if (productId != null && productId!.isNotEmpty)
        'product_id': parsedId ?? productId,
      'name': name,
      if (hsnCode.isNotEmpty) 'hsn_code': hsnCode,
      'qty': qty,
      if (unit.isNotEmpty) 'unit': unit,
      'rate': rate,
      'discount': double.parse(discount.toStringAsFixed(2)),
      'gst_rate': gstRate,
      'cgst': double.parse(cgst.toStringAsFixed(2)),
      'sgst': double.parse(sgst.toStringAsFixed(2)),
      'igst': double.parse(igst.toStringAsFixed(2)),
      'total': double.parse(total.toStringAsFixed(2)),
    };
  }
}

@immutable
class SalesInvoiceModel {
  final String id;
  final String invoiceNumber;
  final String? customerId;
  final String customerName;
  final String billedBy;
  final String customerEmail;
  final String customerGstin;
  final String billingAddress;
  final String shippingAddress;
  final String placeOfSupply;
  final String customerPoNumber;
  final DateTime? invoiceDate;
  final DateTime? createdAt;
  final DateTime? dueDate;
  final String rawInvoiceDate;
  final String rawDueDate;
  final String invoiceType;
  final String paymentMode;
  final String status;
  final String source;
  final double subtotal;
  final double discountTotal;
  final double taxTotal;
  final double grandTotal;
  final double amountPaid;
  final double balanceDue;
  final String notes;
  final String? branchId;
  final String? bankAccountId;
  final int loyaltyPointsRedeemed;
  final String? irn;
  final String? ackNo;
  final String? ackDate;
  final String? qrCode;
  final String? ewayBillNo;
  final String? ewayValidUpto;
  final List<SalesInvoiceItemModel> items;

  const SalesInvoiceModel({
    required this.id,
    required this.invoiceNumber,
    this.customerId,
    required this.customerName,
    this.billedBy = '',
    this.customerEmail = '',
    this.customerGstin = '',
    this.billingAddress = '',
    this.shippingAddress = '',
    this.placeOfSupply = '',
    this.customerPoNumber = '',
    this.invoiceDate,
    this.createdAt,
    this.dueDate,
    this.rawInvoiceDate = '',
    this.rawDueDate = '',
    this.invoiceType = 'GST',
    this.paymentMode = 'Cash',
    required this.status,
    this.source = 'invoice',
    required this.subtotal,
    this.discountTotal = 0.0,
    required this.taxTotal,
    required this.grandTotal,
    this.amountPaid = 0.0,
    this.balanceDue = 0.0,
    this.notes = '',
    this.branchId,
    this.bankAccountId,
    this.loyaltyPointsRedeemed = 0,
    this.irn,
    this.ackNo,
    this.ackDate,
    this.qrCode,
    this.ewayBillNo,
    this.ewayValidUpto,
    this.items = const [],
  });

  String get normalizedStatus => status.trim().toLowerCase();

  bool get isPos {
    final s = source.toLowerCase();
    final no = invoiceNumber.toUpperCase();
    return invoiceType.trim().toLowerCase() == 'pos' ||
        s.contains('pos') || no.startsWith('POS-');
  }

  bool get isCancelled =>
      normalizedStatus == 'cancelled' ||
      normalizedStatus == 'canceled' ||
      normalizedStatus == 'void' ||
      normalizedStatus == 'deleted';

  bool get isPaid =>
      !isCancelled && (normalizedStatus == 'paid' || balanceDue <= 0.005);

  bool get isPartial =>
      !isCancelled &&
      !isPaid &&
      (normalizedStatus == 'partial' ||
          normalizedStatus == 'partially_paid' ||
          amountPaid > 0.0);

  bool get hasEInvoice => irn != null && irn!.trim().isNotEmpty;

  String get displayStatus {
    if (isCancelled) return 'Cancelled';
    if (isPaid) return 'Paid';
    if (isPartial) return 'Partial';
    if (normalizedStatus == 'overdue') return 'Overdue';
    if (normalizedStatus == 'draft') return 'Draft';
    return status.trim().isEmpty
        ? 'Unpaid'
        : '${status.trim()[0].toUpperCase()}${status.trim().substring(1)}';
  }

  SalesInvoiceModel copyWith({
    String? id,
    String? invoiceNumber,
    String? customerId,
    String? customerName,
    String? customerEmail,
    String? customerGstin,
    String? billingAddress,
    String? shippingAddress,
    String? customerPoNumber,
    DateTime? invoiceDate,
    DateTime? dueDate,
    String? rawInvoiceDate,
    String? rawDueDate,
    String? invoiceType,
    String? paymentMode,
    String? status,
    String? source,
    double? subtotal,
    double? discountTotal,
    double? taxTotal,
    double? grandTotal,
    double? amountPaid,
    double? balanceDue,
    String? notes,
    String? branchId,
    String? irn,
    String? ackNo,
    String? ackDate,
    String? qrCode,
    String? ewayBillNo,
    String? ewayValidUpto,
    List<SalesInvoiceItemModel>? items,
  }) {
    return SalesInvoiceModel(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      billedBy: billedBy,
      customerEmail: customerEmail ?? this.customerEmail,
      customerGstin: customerGstin ?? this.customerGstin,
      billingAddress: billingAddress ?? this.billingAddress,
      shippingAddress: shippingAddress ?? this.shippingAddress,
      customerPoNumber: customerPoNumber ?? this.customerPoNumber,
      invoiceDate: invoiceDate ?? this.invoiceDate,
      createdAt: createdAt,
      dueDate: dueDate ?? this.dueDate,
      rawInvoiceDate: rawInvoiceDate ?? this.rawInvoiceDate,
      rawDueDate: rawDueDate ?? this.rawDueDate,
      invoiceType: invoiceType ?? this.invoiceType,
      paymentMode: paymentMode ?? this.paymentMode,
      status: status ?? this.status,
      source: source ?? this.source,
      subtotal: subtotal ?? this.subtotal,
      discountTotal: discountTotal ?? this.discountTotal,
      taxTotal: taxTotal ?? this.taxTotal,
      grandTotal: grandTotal ?? this.grandTotal,
      amountPaid: amountPaid ?? this.amountPaid,
      balanceDue: balanceDue ?? this.balanceDue,
      notes: notes ?? this.notes,
      branchId: branchId ?? this.branchId,
      irn: irn ?? this.irn,
      ackNo: ackNo ?? this.ackNo,
      ackDate: ackDate ?? this.ackDate,
      qrCode: qrCode ?? this.qrCode,
      ewayBillNo: ewayBillNo ?? this.ewayBillNo,
      ewayValidUpto: ewayValidUpto ?? this.ewayValidUpto,
      items: items ?? this.items,
    );
  }

  factory SalesInvoiceModel.fromJson(Map<String, dynamic> json) {
    final custObj = json['customer'] is Map
        ? Map<String, dynamic>.from(json['customer'] as Map)
        : const <String, dynamic>{};

    final rawItems = extractInvoiceJsonList(json['items']);
    final items = rawItems.map(SalesInvoiceItemModel.fromJson).toList();

    final grand = _numVal(
      json['grand_total'] ?? json['grandTotal'] ?? json['total_amount'] ?? json['total'] ?? json['amount'],
    );
    final subtotal = _numVal(json['subtotal'] ?? json['sub_total'], grand);
    final taxTotal = _numVal(json['tax_total'] ?? json['taxTotal'] ?? json['gst_total'] ?? json['tax_amount']);
    final paid = _numVal(json['amount_paid'] ?? json['paid_amount'] ?? json['paid']);
    final rawBalance = json['balance_due'] ?? json['balanceDue'] ?? json['due_amount'];
    final balance = rawBalance != null
        ? _numVal(rawBalance)
        : (grand - paid).clamp(0.0, double.infinity);

    final id = _strVal(json, ['id', 'invoice_id', 'invoiceId']);
    final invNo = _strVal(
      json,
      ['invoice_number', 'invoiceNumber', 'bill_number', 'number'],
      id.isNotEmpty ? 'INV-$id' : 'INV',
    );
    final custId = _strVal(json, ['customer_id', 'customerId']).isNotEmpty
        ? _strVal(json, ['customer_id', 'customerId'])
        : _strVal(custObj, ['id', 'customer_id']);

    final invDateStr = _strVal(json, ['invoice_date', 'invoiceDate', 'date', 'created_at']);
    final dueDateStr = _strVal(json, ['due_date', 'dueDate']);

    final statusStr = _strVal(
      json,
      ['status', 'payment_status'],
      balance <= 0.005 ? 'paid' : (paid > 0 ? 'partial' : 'unpaid'),
    );

    return SalesInvoiceModel(
      id: id,
      invoiceNumber: invNo,
      customerId: custId.isEmpty ? null : custId,
      customerName: _strVal(
        json,
        ['customer_name', 'customerName', 'client_name'],
        _strVal(custObj, ['name', 'customer_name'], 'Customer'),
      ),
      billedBy: _strVal(json, ['billed_by', 'billedBy']),
      customerEmail: _strVal(
        json,
        ['customer_email', 'client_email', 'email'],
        _strVal(custObj, ['email']),
      ),
      customerGstin: _strVal(
        json,
        ['customer_gstin', 'client_gstin', 'gstin', 'gst'],
        _strVal(custObj, ['gstin', 'gst']),
      ),
      billingAddress: _strVal(
        json,
        ['billing_address'],
        _strVal(custObj, ['billing_address', 'address']),
      ),
      shippingAddress: _strVal(
        json,
        ['shipping_address'],
        _strVal(custObj, ['shipping_address', 'address']),
      ),
      placeOfSupply: _strVal(
        json,
        ['place_of_supply', 'placeOfSupply'],
        _strVal(custObj, ['place_of_supply', 'state']),
      ),
      customerPoNumber: _strVal(json, ['po_number', 'customer_po_number']),
      invoiceDate: _dateVal(invDateStr),
      createdAt: _dateVal(_strVal(json, ['created_at', 'createdAt'])),
      dueDate: _dateVal(dueDateStr),
      rawInvoiceDate: invDateStr,
      rawDueDate: dueDateStr,
      invoiceType: _strVal(json, ['invoice_type', 'type'], 'GST'),
      paymentMode: _strVal(json, ['payment_mode', 'paymentMode'], 'Cash'),
      status: statusStr,
      source: _strVal(json, ['source', 'channel', 'origin'], invNo.startsWith('POS-') ? 'pos' : 'invoice'),
      subtotal: subtotal,
      discountTotal: _numVal(json['discount_total'] ?? json['discount_amount'] ?? json['discount']),
      taxTotal: taxTotal,
      grandTotal: grand,
      amountPaid: paid,
      balanceDue: balance,
      notes: _strVal(json, ['notes', 'remarks']),
      branchId: _strVal(json, ['branch_id', 'branchId']).isEmpty
          ? null
          : _strVal(json, ['branch_id', 'branchId']),
      irn: () {
        final eInv = json['einvoice'] is Map
            ? Map<String, dynamic>.from(json['einvoice'] as Map)
            : (json['e_invoice'] is Map
                ? Map<String, dynamic>.from(json['e_invoice'] as Map)
                : const <String, dynamic>{});
        final v = _strVal(json, ['irn', 'irn_no', 'irn_number', 'Irn']);
        if (v.isNotEmpty) return v;
        final nested = _strVal(eInv, ['irn', 'irn_no', 'irn_number', 'Irn']);
        return nested.isEmpty ? null : nested;
      }(),
      ackNo: () {
        final eInv = json['einvoice'] is Map
            ? Map<String, dynamic>.from(json['einvoice'] as Map)
            : (json['e_invoice'] is Map
                ? Map<String, dynamic>.from(json['e_invoice'] as Map)
                : const <String, dynamic>{});
        final v = _strVal(json, ['ack_no', 'ackno', 'ackNo', 'AckNo']);
        if (v.isNotEmpty) return v;
        final nested = _strVal(eInv, ['ack_no', 'ackno', 'ackNo', 'AckNo']);
        return nested.isEmpty ? null : nested;
      }(),
      ackDate: () {
        final eInv = json['einvoice'] is Map
            ? Map<String, dynamic>.from(json['einvoice'] as Map)
            : (json['e_invoice'] is Map
                ? Map<String, dynamic>.from(json['e_invoice'] as Map)
                : const <String, dynamic>{});
        final v = _strVal(json, ['ack_date', 'ackdt', 'ackDate', 'AckDt']);
        if (v.isNotEmpty) return v;
        final nested = _strVal(eInv, ['ack_date', 'ackdt', 'ackDate', 'AckDt']);
        return nested.isEmpty ? null : nested;
      }(),
      qrCode: () {
        final eInv = json['einvoice'] is Map
            ? Map<String, dynamic>.from(json['einvoice'] as Map)
            : (json['e_invoice'] is Map
                ? Map<String, dynamic>.from(json['e_invoice'] as Map)
                : const <String, dynamic>{});
        final v = _strVal(json, ['qr_code', 'signedqrcode', 'qrCode', 'SignedQRCode']);
        if (v.isNotEmpty) return v;
        final nested = _strVal(eInv, ['qr_code', 'signedqrcode', 'qrCode', 'SignedQRCode']);
        return nested.isEmpty ? null : nested;
      }(),
      ewayBillNo: () {
        final ewb = json['eway_bill'] is Map
            ? Map<String, dynamic>.from(json['eway_bill'] as Map)
            : (json['ewayBill'] is Map
                ? Map<String, dynamic>.from(json['ewayBill'] as Map)
                : const <String, dynamic>{});
        final v = _strVal(json, ['eway_bill_no', 'ewayBillNo', 'ewb_no', 'eway_number']);
        if (v.isNotEmpty) return v;
        final nested = _strVal(ewb, ['eway_bill_no', 'ewayBillNo', 'ewb_no', 'ewbNo']);
        return nested.isEmpty ? null : nested;
      }(),
      ewayValidUpto: () {
        final ewb = json['eway_bill'] is Map
            ? Map<String, dynamic>.from(json['eway_bill'] as Map)
            : (json['ewayBill'] is Map
                ? Map<String, dynamic>.from(json['ewayBill'] as Map)
                : const <String, dynamic>{});
        final v = _strVal(json, ['valid_upto', 'eway_valid_upto', 'validUpto']);
        if (v.isNotEmpty) return v;
        final nested = _strVal(ewb, ['valid_upto', 'eway_valid_upto', 'validUpto']);
        return nested.isEmpty ? null : nested;
      }(),
      items: items,
    );
  }

  Map<String, dynamic> toApiPayload({String? activeBranchId}) {
    final parsedCustId = customerId != null ? int.tryParse(customerId!) : null;
    final effectiveBranch = branchId ?? activeBranchId;
    final parsedBranch = effectiveBranch != null ? int.tryParse(effectiveBranch) : null;

    return {
      if (invoiceNumber.isNotEmpty) 'invoice_number': invoiceNumber,
      if (customerId != null && customerId!.isNotEmpty)
        'customer_id': parsedCustId ?? customerId,
      'customer_name': customerName,
      if (customerGstin.isNotEmpty) 'customer_gstin': customerGstin,
      if (customerEmail.isNotEmpty) 'customer_email': customerEmail,
      if (placeOfSupply.isNotEmpty) 'place_of_supply': placeOfSupply,
      if (shippingAddress.isNotEmpty) 'shipping_address': shippingAddress,
      if (customerPoNumber.isNotEmpty) 'po_number': customerPoNumber,
      if (rawInvoiceDate.isNotEmpty) 'invoice_date': rawInvoiceDate,
      if (rawDueDate.isNotEmpty) 'due_date': rawDueDate,
      if (invoiceType.isNotEmpty) 'invoice_type': invoiceType,
      if (paymentMode.isNotEmpty) 'payment_mode': paymentMode,
      if (status.isNotEmpty) 'status': status,
      if (bankAccountId != null && bankAccountId!.isNotEmpty)
        'bank_account_id': int.tryParse(bankAccountId!) ?? bankAccountId,
      if (loyaltyPointsRedeemed > 0)
        'loyalty_points_redeemed': loyaltyPointsRedeemed,
      'amount_paid': double.parse(amountPaid.toStringAsFixed(2)),
      'subtotal': double.parse(subtotal.toStringAsFixed(2)),
      if (discountTotal > 0)
        'discount_total': double.parse(discountTotal.toStringAsFixed(2)),
      'tax_total': double.parse(taxTotal.toStringAsFixed(2)),
      'grand_total': double.parse(grandTotal.toStringAsFixed(2)),
      if (notes.isNotEmpty) 'notes': notes,
      if (effectiveBranch != null && effectiveBranch.isNotEmpty)
        'branch_id': parsedBranch ?? effectiveBranch,
      'items': items.map((e) => e.toApiJson()).toList(),
    };
  }
}

@immutable
class InvoicePaymentModel {
  final String id;
  final String? invoiceId;
  final double amount;
  final String paymentMode;
  final String paymentDate;
  final String referenceNo;
  final String notes;
  final String status;

  const InvoicePaymentModel({
    required this.id,
    this.invoiceId,
    required this.amount,
    required this.paymentMode,
    required this.paymentDate,
    this.referenceNo = '',
    this.notes = '',
    this.status = 'completed',
  });

  factory InvoicePaymentModel.fromJson(Map<String, dynamic> json) {
    return InvoicePaymentModel(
      id: _strVal(json, ['id', 'payment_id']),
      invoiceId: _strVal(json, ['invoice_id', 'invoiceId']).isEmpty
          ? null
          : _strVal(json, ['invoice_id', 'invoiceId']),
      amount: _numVal(json['amount']),
      paymentMode: _strVal(json, ['payment_mode', 'paymentMode', 'mode'], 'Cash'),
      paymentDate: _strVal(json, ['payment_date', 'paymentDate', 'created_at', 'date']),
      referenceNo: _strVal(json, ['reference_no', 'referenceNo', 'utr']),
      notes: _strVal(json, ['notes', 'note']),
      status: _strVal(json, ['status'], 'completed'),
    );
  }
}

enum SalesReturnKind { sales, warranty }

@immutable
class SalesReturnItemModel {
  final String? productId;
  final String name;
  final String serialNumber;
  final String warrantyPeriod;
  final double qty;
  final double rate;
  final double gstRate;
  final double total;

  const SalesReturnItemModel({
    this.productId,
    this.name = '',
    this.serialNumber = '',
    this.warrantyPeriod = '',
    required this.qty,
    required this.rate,
    this.gstRate = 0,
    required this.total,
  });

  factory SalesReturnItemModel.fromJson(Map<String, dynamic> json) {
    final qty = _numVal(json['return_quantity'] ?? json['quantity'] ?? json['qty']);
    final rate = _numVal(json['price'] ?? json['rate']);
    final gst = _numVal(json['gst_percentage'] ?? json['gst_rate'] ?? json['gstRate']);
    final total = json['total'] != null
        ? _numVal(json['total'])
        : (qty * rate) * (1 + gst / 100.0);
    return SalesReturnItemModel(
      productId: _strVal(json, ['product_id', 'productId']).isEmpty
          ? null
          : _strVal(json, ['product_id', 'productId']),
      name: _strVal(json, ['product_name', 'name']),
      serialNumber: _strVal(json, ['serial_number', 'serialNumber', 'imei']),
      warrantyPeriod: _strVal(json, ['warranty_period', 'warrantyPeriod']),
      qty: qty,
      rate: rate,
      gstRate: gst,
      total: total,
    );
  }

  Map<String, dynamic> toApiJson({bool legacySalesFields = true}) {
    final parsedId = productId != null ? int.tryParse(productId!) : null;
    return {
      if (productId != null && productId!.isNotEmpty)
        'product_id': parsedId ?? productId,
      if (name.isNotEmpty) 'product_name': name,
      if (serialNumber.isNotEmpty) 'serial_number': serialNumber,
      if (warrantyPeriod.isNotEmpty) 'warranty_period': warrantyPeriod,
      'return_quantity': qty,
      'quantity': qty,
      'price': rate,
      'gst_percentage': gstRate,
      if (legacySalesFields) ...{
        if (name.isNotEmpty) 'name': name,
        'qty': qty,
        'rate': rate,
        'gst_rate': gstRate,
      },
      'total': double.parse(total.toStringAsFixed(2)),
    };
  }
}

@immutable
class SalesReturnModel {
  final String id;
  final String returnNumber;
  final String? invoiceId;
  final String invoiceNumber;
  final String? customerId;
  final String customerName;
  final String returnDate;
  final String reason;
  final double totalAmount;
  final String status;
  final String warehouseName;
  final String productName;
  final String serialNumber;
  final String warrantyPeriod;
  final String claimType;
  final String refundStatus;
  final String inspectionStatus;
  final String type;
  final List<SalesReturnItemModel> items;

  const SalesReturnModel({
    required this.id,
    required this.returnNumber,
    this.invoiceId,
    this.invoiceNumber = '',
    this.customerId,
    required this.customerName,
    required this.returnDate,
    this.reason = '',
    required this.totalAmount,
    required this.status,
    this.warehouseName = '',
    this.productName = '',
    this.serialNumber = '',
    this.warrantyPeriod = '',
    this.claimType = '',
    this.refundStatus = '',
    this.inspectionStatus = '',
    this.type = 'sales',
    this.items = const [],
  });

  bool get isWarranty => const {'warranty', 'replacement', 'warranty_claim'}
      .contains(type.trim().toLowerCase());

  String get claimLabel {
    if (claimType.isNotEmpty) return claimType;
    if (!isWarranty) return '';
    return type.trim().toLowerCase() == 'replacement' ? 'Replacement' : 'Warranty';
  }

  bool get isPurchaseReturn {
    final t = type.toLowerCase();
    final no = returnNumber.toUpperCase();
    return t == 'purchase' || no.startsWith('PR-') || no.startsWith('DN-');
  }

  factory SalesReturnModel.fromJson(Map<String, dynamic> json) {
    final custObj = json['customer'] is Map
        ? Map<String, dynamic>.from(json['customer'] as Map)
        : const <String, dynamic>{};
    final invObj = json['invoice'] is Map
        ? Map<String, dynamic>.from(json['invoice'] as Map)
        : const <String, dynamic>{};
    final items = extractInvoiceJsonList(json['items'])
        .map(SalesReturnItemModel.fromJson)
        .toList();

    final id = _strVal(json, ['id', 'return_id']);
    final refNo = _strVal(
      json,
      ['return_number', 'credit_note_no', 'reference', 'number'],
      id,
    );
    final invNo = _strVal(
      json,
      ['invoice_number', 'invoiceNumber', 'original_invoice'],
      _strVal(invObj, ['invoice_number', 'number'], _strVal(json, ['invoice_id'])),
    );
    final custName = _strVal(
      json,
      ['customer_name', 'customerName', 'client_name', 'supplier_name'],
      _strVal(custObj, ['name', 'customer_name']),
    );

    return SalesReturnModel(
      id: id,
      returnNumber: refNo,
      invoiceId: _strVal(json, ['invoice_id', 'invoiceId']).isEmpty
          ? null
          : _strVal(json, ['invoice_id', 'invoiceId']),
      invoiceNumber: invNo,
      customerId: _strVal(json, ['customer_id', 'customerId']).isEmpty
          ? null
          : _strVal(json, ['customer_id', 'customerId']),
      customerName: custName,
      returnDate: _strVal(json, ['return_date', 'returnDate', 'date', 'created_at']),
      reason: _strVal(json, ['reason', 'notes', 'remarks']),
      totalAmount: _numVal(json['refund_amount'] ?? json['total_amount'] ?? json['amount'] ?? json['total']),
      status: _strVal(json, ['status']).toUpperCase(),
      warehouseName: _strVal(json, ['warehouse_name', 'godown_name', 'warehouse']),
      type: _strVal(json, ['return_type', 'type'], 'sales'),
      productName: _strVal(json, ['product_name', 'productName'],
        items.map((item) => item.name).where((name) => name.isNotEmpty).toSet().join(', ')),
      serialNumber: _strVal(json, ['serial_number', 'serialNumber', 'imei'],
        items.map((item) => item.serialNumber).where((serial) => serial.isNotEmpty).toSet().join(', ')),
      warrantyPeriod: _strVal(json, ['warranty_period', 'warrantyPeriod'],
        items.map((item) => item.warrantyPeriod).where((period) => period.isNotEmpty).toSet().join(', ')),
      claimType: _strVal(json, ['claim_type', 'claimType']),
      refundStatus: _strVal(json, ['refund_status', 'refundStatus']),
      inspectionStatus: _strVal(json, ['inspection_status', 'inspectionStatus']),
      items: items,
    );
  }
}

@immutable
class DeliveryDriver {
  const DeliveryDriver({
    required this.name,
    required this.vehicleNumber,
    required this.vehicleType,
    required this.mobile,
    required this.status,
  });

  final String name;
  final String vehicleNumber;
  final String vehicleType;
  final String mobile;
  final String status;

  factory DeliveryDriver.fromJson(Map<String, dynamic> json) => DeliveryDriver(
    name: _strVal(json, ['name', 'driver_name']),
    vehicleNumber: _strVal(json, ['vehicle_number', 'vehicle']),
    vehicleType: _strVal(json, ['vehicle_type']),
    mobile: _strVal(json, ['mobile', 'phone']),
    status: _strVal(json, ['status']),
  );

  Map<String, String> toApiJson() => {
    'name': name,
    'vehicle_number': vehicleNumber,
    'vehicle': vehicleNumber,
    'vehicle_type': vehicleType,
    'mobile': mobile.isEmpty ? 'N/A' : mobile,
    'status': status,
  };
}

@immutable
class DeliveryChallanModel {
  final String id;
  final String challanNo;
  final String deliveryNumber;
  final String? customerId;
  final String customerName;
  final String shippingAddress;
  final String city;
  final String stateName;
  final String pincode;
  final String driverName;
  final String vehicleNo;
  final String contactNumber;
  final String courierName;
  final String trackingNumber;
  final String deliveryStatus;
  final String dispatchStatus;
  final int packageCount;
  final double packageWeight;
  final String warehouseId;
  final String dispatchBy;
  final String otpCode;
  final bool isVerified;
  final String? verifiedAt;
  final String? deliveredDate;
  final String? invoiceNumber;
  final String challanType;
  final String challanDate;
  final String status;
  final List<Map<String, dynamic>> items;

  const DeliveryChallanModel({
    required this.id,
    required this.challanNo,
    this.deliveryNumber = '',
    this.customerId,
    required this.customerName,
    this.shippingAddress = '',
    this.city = '',
    this.stateName = '',
    this.pincode = '',
    this.driverName = '',
    this.vehicleNo = '',
    this.contactNumber = '',
    this.courierName = '',
    this.trackingNumber = '',
    this.deliveryStatus = 'Packed',
    this.dispatchStatus = 'pending',
    this.packageCount = 1,
    this.packageWeight = 1.0,
    this.warehouseId = '',
    this.dispatchBy = '',
    this.otpCode = '',
    this.isVerified = false,
    this.verifiedAt,
    this.deliveredDate,
    this.invoiceNumber,
    this.challanType = 'GST',
    required this.challanDate,
    required this.status,
    this.items = const [],
  });

  bool get isDelivered =>
      isVerified ||
      deliveryStatus.trim().toLowerCase() == 'delivered' ||
      dispatchStatus.trim().toLowerCase() == 'delivered' ||
      status.trim().toLowerCase() == 'delivered';

  String get fullAddress {
    final parts = [
      if (shippingAddress.trim().isNotEmpty) shippingAddress.trim(),
      if (city.trim().isNotEmpty) city.trim(),
      if (stateName.trim().isNotEmpty) stateName.trim(),
      if (pincode.trim().isNotEmpty) pincode.trim(),
    ];
    return parts.isEmpty ? '—' : parts.join(', ');
  }

  DeliveryChallanModel copyWith({
    bool? isVerified,
    String? deliveryStatus,
    String? dispatchStatus,
    String? status,
    String? verifiedAt,
    String? deliveredDate,
  }) {
    return DeliveryChallanModel(
      id: id,
      challanNo: challanNo,
      deliveryNumber: deliveryNumber,
      customerId: customerId,
      customerName: customerName,
      shippingAddress: shippingAddress,
      city: city,
      stateName: stateName,
      pincode: pincode,
      driverName: driverName,
      vehicleNo: vehicleNo,
      contactNumber: contactNumber,
      courierName: courierName,
      trackingNumber: trackingNumber,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      dispatchStatus: dispatchStatus ?? this.dispatchStatus,
      packageCount: packageCount,
      packageWeight: packageWeight,
      warehouseId: warehouseId,
      dispatchBy: dispatchBy,
      otpCode: otpCode,
      isVerified: isVerified ?? this.isVerified,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      deliveredDate: deliveredDate ?? this.deliveredDate,
      invoiceNumber: invoiceNumber,
      challanType: challanType,
      challanDate: challanDate,
      status: status ?? this.status,
      items: items,
    );
  }

  factory DeliveryChallanModel.fromJson(
    Map<String, dynamic> json, {
    String fallbackCustomer = 'Customer',
    String? fallbackInvoiceNo,
    String fallbackDate = '',
    String fallbackVehicle = '',
  }) {
    final id = _strVal(json, ['id', 'challan_id']);
    final no = _strVal(
      json,
      ['challan_number', 'challan_no', 'challanNo', 'number'],
      'DC-$id',
    );
    final invRef = _strVal(
      json,
      ['linked_invoice_id', 'invoice_number', 'invoiceNumber'],
    );
    final delStatus = _strVal(json, ['delivery_status', 'status'], 'Packed');
    final dispStatus = _strVal(json, ['dispatch_status'], 'pending');
    final verifiedRaw = json['is_verified'];
    final isVer = verifiedRaw == true ||
        verifiedRaw == 1 ||
        verifiedRaw?.toString().toLowerCase() == 'true' ||
        delStatus.toLowerCase() == 'delivered';

    return DeliveryChallanModel(
      id: id,
      challanNo: no,
      deliveryNumber: _strVal(
        json,
        ['delivery_number', 'delivery_id', 'deliveryNo'],
        no,
      ),
      customerId: _strVal(json, ['customer_id', 'customerId']).isEmpty
          ? null
          : _strVal(json, ['customer_id', 'customerId']),
      customerName:
          _strVal(json, ['customer_name', 'customerName'], fallbackCustomer),
      shippingAddress: _strVal(json, ['shipping_address', 'address']),
      city: _strVal(json, ['city']),
      stateName: _strVal(json, ['state']),
      pincode: _strVal(json, ['pincode']),
      driverName: _strVal(json, ['driver_name', 'driverName']),
      vehicleNo: _strVal(
        json,
        ['vehicle_number', 'vehicle_no', 'vehicleNo'],
        fallbackVehicle,
      ),
      contactNumber: _strVal(json, ['contact_number', 'phone']),
      courierName: _strVal(json, ['courier_name'], 'CLIKS Logistics'),
      trackingNumber: _strVal(json, ['tracking_number', 'tracking_no']),
      deliveryStatus: delStatus,
      dispatchStatus: dispStatus,
      packageCount: _numVal(json['package_count'], 1).toInt(),
      packageWeight: _numVal(json['package_weight'], 1.0),
      warehouseId: _strVal(json, ['warehouse_id']),
      dispatchBy: _strVal(json, ['dispatch_by'], 'Staff'),
      otpCode: _strVal(json, ['otp_code', 'otp']),
      isVerified: isVer,
      verifiedAt: json['verified_at']?.toString(),
      deliveredDate: json['delivered_date']?.toString(),
      invoiceNumber: invRef.isEmpty ? fallbackInvoiceNo : invRef,
      challanType: _strVal(json, ['challan_type'], 'GST'),
      challanDate: _strVal(json, ['challan_date', 'challanDate'], fallbackDate),
      status: delStatus.toUpperCase(),
      items: extractInvoiceJsonList(json['items']),
    );
  }
}

@immutable
class EInvoiceRecordModel {
  final String invoiceId;
  final String invoiceNumber;
  final String customerName;
  final String customerGstin;
  final String irn;
  final String ackNo;
  final String ackDate;
  final String qrCode;
  final double taxableValue;
  final double taxAmount;
  final double totalAmount;

  const EInvoiceRecordModel({
    required this.invoiceId,
    required this.invoiceNumber,
    required this.customerName,
    this.customerGstin = '',
    required this.irn,
    required this.ackNo,
    required this.ackDate,
    required this.qrCode,
    required this.taxableValue,
    required this.taxAmount,
    required this.totalAmount,
  });

  factory EInvoiceRecordModel.fromGenerationJson(
    Map<String, dynamic> json, {
    required SalesInvoiceModel sourceInvoice,
  }) {
    return EInvoiceRecordModel(
      invoiceId: sourceInvoice.id,
      invoiceNumber: sourceInvoice.invoiceNumber,
      customerName: sourceInvoice.customerName,
      customerGstin: sourceInvoice.customerGstin,
      irn: _strVal(json, ['irn', 'Irn', 'irn_no']),
      ackNo: _strVal(json, ['ack_no', 'AckNo', 'ackNo']),
      ackDate: _strVal(json, ['ack_date', 'AckDt', 'ackDate']),
      qrCode: _strVal(json, ['qr_code', 'SignedQRCode', 'qrCode']),
      taxableValue: sourceInvoice.subtotal,
      taxAmount: sourceInvoice.taxTotal,
      totalAmount: sourceInvoice.grandTotal,
    );
  }
}

@immutable
class EWayBillRecordModel {
  final String ewayBillNo;
  final String invoiceId;
  final String invoiceNumber;
  final String carrierName;
  final String transporterId;
  final String vehicleNo;
  final double distanceKm;
  final String transportMode;
  final String validUpto;
  final String routeLabel;
  final String status;

  const EWayBillRecordModel({
    required this.ewayBillNo,
    required this.invoiceId,
    required this.invoiceNumber,
    required this.carrierName,
    required this.transporterId,
    required this.vehicleNo,
    required this.distanceKm,
    required this.transportMode,
    required this.validUpto,
    required this.routeLabel,
    this.status = 'ACTIVE',
  });

  factory EWayBillRecordModel.fromGenerationJson(
    Map<String, dynamic> json, {
    required SalesInvoiceModel sourceInvoice,
    required String carrierName,
    required String transporterId,
    required String vehicleNo,
    required double distanceKm,
    required String transportMode,
    required String routeLabel,
  }) {
    return EWayBillRecordModel(
      ewayBillNo: _strVal(json, ['eway_bill_no', 'ewayBillNo', 'ewbNo']),
      invoiceId: sourceInvoice.id,
      invoiceNumber: sourceInvoice.invoiceNumber,
      carrierName: carrierName.isEmpty ? transporterId : carrierName,
      transporterId: transporterId,
      vehicleNo: vehicleNo,
      distanceKm: distanceKm,
      transportMode: transportMode,
      validUpto: _strVal(json, ['valid_upto', 'validUpto', 'validity']),
      routeLabel: routeLabel,
      status: _strVal(json, ['status'], 'ACTIVE').toUpperCase(),
    );
  }
}

@immutable
class SalesInvoiceCustomerModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String gstin;
  final String billingAddress;
  final String shippingAddress;
  final String placeOfSupply;
  final int loyaltyPoints;

  const SalesInvoiceCustomerModel({
    required this.id,
    required this.name,
    this.email = '',
    this.phone = '',
    this.gstin = '',
    this.billingAddress = '',
    this.shippingAddress = '',
    this.placeOfSupply = '',
    this.loyaltyPoints = 0,
  });

  factory SalesInvoiceCustomerModel.fromJson(Map<String, dynamic> json) {
    final addr = _strVal(json, ['billing_address', 'address', 'location']);
    return SalesInvoiceCustomerModel(
      id: _strVal(json, ['id', 'customer_id', 'customerId']),
      name: _strVal(json, ['name', 'customer_name', 'company_name'], 'Customer'),
      email: _strVal(json, ['email']),
      phone: _strVal(json, ['phone', 'mobile']),
      gstin: _strVal(json, ['gstin', 'gst_number', 'tax_id']),
      billingAddress: addr,
      shippingAddress: _strVal(json, ['shipping_address'], addr),
      placeOfSupply: _strVal(json, ['place_of_supply', 'state']),
      loyaltyPoints: _numVal(
        json['loyalty_points'] ?? json['points'] ?? json['points_balance'],
      ).round(),
    );
  }
}

@immutable
class SalesInvoiceProductModel {
  final String id;
  final String name;
  final String warrantyPeriod;
  final String sku;
  final String barcode;
  final String hsnCode;
  final String unit;
  final double sellingPrice;
  final double purchasePrice;
  final int stockQuantity;
  final bool isUnlimited;
  final String productType;
  final double gstRate;

  const SalesInvoiceProductModel({
    required this.id,
    required this.name,
    this.warrantyPeriod = '',
    this.sku = '',
    this.barcode = '',
    this.hsnCode = '',
    this.unit = 'Pcs',
    required this.sellingPrice,
    this.purchasePrice = 0.0,
    this.stockQuantity = 0,
    this.isUnlimited = false,
    this.productType = 'physical',
    this.gstRate = 18.0,
  });

  factory SalesInvoiceProductModel.fromJson(Map<String, dynamic> json) {
    return SalesInvoiceProductModel(
      id: _strVal(json, ['id', '_id', 'product_id', 'productId']),
      warrantyPeriod: _strVal(json, ['warranty_period', 'warrantyPeriod']),
      name: _strVal(json, ['name', 'product_name', 'title'], 'Product'),
      sku: _strVal(json, ['sku', 'product_code', 'code']),
      barcode: _strVal(json, ['barcode', 'ean', 'upc', 'sku']),
      hsnCode: _strVal(json, ['hsn_code', 'hsn', 'sac']),
      unit: _strVal(json, ['unit', 'uom'], 'Pcs'),
      sellingPrice: _numVal(
        json['selling_price'] ??
            json['sellingPrice'] ??
            json['sell_price'] ??
            json['price'] ??
            json['rate'],
      ),
      purchasePrice: _numVal(
        json['purchase_price'] ?? json['purchasePrice'] ?? json['buy_price'],
      ),
      stockQuantity: _numVal(
        json['stock_quantity'] ?? json['stock'] ?? json['quantity'],
      ).round(),
      isUnlimited: json['is_unlimited'] == true,
      productType: _strVal(json, ['product_type', 'type'], 'physical'),
      gstRate: _numVal(
        json['gst_rate'] ?? json['gstRate'] ?? json['tax_rate'],
        18.0,
      ),
    );
  }
}

@immutable
class BusinessProfileSummary {
  final String businessName;
  final String gstin;
  final String state;
  final String address;
  final String email;

  const BusinessProfileSummary({
    this.businessName = '',
    this.gstin = '',
    this.state = '',
    this.address = '',
    this.email = '',
  });

  factory BusinessProfileSummary.fromJson(Map<String, dynamic> json) {
    return BusinessProfileSummary(
      businessName: _strVal(json, ['business_name', 'company_name', 'name']),
      gstin: _strVal(json, ['gstin', 'gst_number']),
      state: _strVal(json, ['state', 'state_name']),
      address: _strVal(json, ['address', 'business_address']),
      email: _strVal(json, ['email', 'business_email']),
    );
  }
}

@immutable
class InvoiceDashboardKpis {
  final double totalInvoiced;
  final double paidRevenue;
  final double outstandingBalance;
  final int activeClientsCount;
  final int totalInvoicesCount;

  const InvoiceDashboardKpis({
    required this.totalInvoiced,
    required this.paidRevenue,
    required this.outstandingBalance,
    required this.activeClientsCount,
    required this.totalInvoicesCount,
  });

  factory InvoiceDashboardKpis.fromInvoices(List<SalesInvoiceModel> invoices) {
    final seenIds = <String>{};
    final distinctClients = <String>{};
    double total = 0.0;
    double paid = 0.0;
    double due = 0.0;

    for (final inv in invoices) {
      if (inv.isCancelled) continue;
      final dedupeKey = inv.id.isNotEmpty
          ? 'id:${inv.id}'
          : 'no:${inv.invoiceNumber}';
      if (!seenIds.add(dedupeKey)) continue;

      total += inv.grandTotal;
      paid += inv.amountPaid;
      due += inv.balanceDue;

      final clientKey = (inv.customerId != null && inv.customerId!.isNotEmpty)
          ? 'cid:${inv.customerId}'
          : 'cname:${inv.customerName.trim().toLowerCase()}';
      if (clientKey != 'cname:' && clientKey != 'cname:walk-in customer') {
        distinctClients.add(clientKey);
      } else if (inv.customerName.trim().isNotEmpty) {
        distinctClients.add(clientKey);
      }
    }

    return InvoiceDashboardKpis(
      totalInvoiced: total,
      paidRevenue: paid,
      outstandingBalance: due,
      activeClientsCount: distinctClients.length,
      totalInvoicesCount: seenIds.length,
    );
  }
}

String _csvCell(String raw) {
  final clean = raw.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
  if (clean.contains(',') || clean.contains('"')) {
    return '"${clean.replaceAll('"', '""')}"';
  }
  return clean;
}

String buildInvoicesCsv(List<SalesInvoiceModel> invoices) {
  final buf = StringBuffer();
  buf.writeln(
    'Invoice Number,Source,Customer ID,Customer Name,Customer GSTIN,Invoice Date,Due Date,Subtotal,Tax Total,Grand Total,Amount Paid,Balance Due,Status,IRN,E-Way Bill No',
  );
  for (final inv in invoices) {
    buf.writeln([
      _csvCell(inv.invoiceNumber),
      _csvCell(inv.isPos ? 'POS' : 'Invoice'),
      _csvCell(inv.customerId ?? ''),
      _csvCell(inv.customerName),
      _csvCell(inv.customerGstin),
      _csvCell(inv.rawInvoiceDate),
      _csvCell(inv.rawDueDate),
      inv.subtotal.toStringAsFixed(2),
      inv.taxTotal.toStringAsFixed(2),
      inv.grandTotal.toStringAsFixed(2),
      inv.amountPaid.toStringAsFixed(2),
      inv.balanceDue.toStringAsFixed(2),
      _csvCell(inv.displayStatus),
      _csvCell(inv.irn ?? ''),
      _csvCell(inv.ewayBillNo ?? ''),
    ].join(','));
  }
  return buf.toString();
}

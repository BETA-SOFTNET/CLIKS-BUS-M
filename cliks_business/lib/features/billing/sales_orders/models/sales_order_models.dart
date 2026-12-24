import 'package:flutter/foundation.dart';

/// Extracts a list of JSON objects from heterogeneous API payload shapes.
List<Map<String, dynamic>> extractSalesOrderJsonList(dynamic payload) {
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
      'orders',
      'items',
      'rows',
      'customers',
      'products',
      'inventory',
      'data',
      'records',
      'results',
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
        final nested = extractSalesOrderJsonList(candidate);
        if (nested.isNotEmpty) return nested;
      }
    }
  }
  return const [];
}

double _parseNum(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  final cleaned = value.toString().replaceAll(',', '').trim();
  if (cleaned.isEmpty) return fallback;
  return double.tryParse(cleaned) ?? fallback;
}

String _pickString(Map<String, dynamic> map, List<String> keys, [String fallback = '']) {
  for (final k in keys) {
    final v = map[k];
    if (v != null) {
      final s = v.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
    }
  }
  return fallback;
}

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  final raw = value.toString().trim();
  if (raw.isEmpty || raw.toLowerCase() == 'null') return null;
  return DateTime.tryParse(raw);
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

@immutable
class SalesOrderItemModel {
  final String? productId;
  final String name;
  final String sku;
  final String hsn;
  final double qty;
  final double rate;
  final double discountPercent;
  final double gstRate;
  final double? explicitTotal;

  const SalesOrderItemModel({
    this.productId,
    required this.name,
    this.sku = '',
    this.hsn = '',
    required this.qty,
    required this.rate,
    this.discountPercent = 0.0,
    this.gstRate = 18.0,
    this.explicitTotal,
  });

  double get grossAmount => qty * rate;
  double get discountAmount => grossAmount * (discountPercent / 100.0);
  double get taxableAmount => (grossAmount - discountAmount).clamp(0.0, double.infinity);
  double get gstAmount => taxableAmount * (gstRate / 100.0);
  double get calculatedTotal => taxableAmount + gstAmount;
  double get effectiveTotal =>
      (explicitTotal != null && explicitTotal! > 0) ? explicitTotal! : calculatedTotal;

  SalesOrderItemModel copyWith({
    String? productId,
    String? name,
    String? sku,
    String? hsn,
    double? qty,
    double? rate,
    double? discountPercent,
    double? gstRate,
    double? explicitTotal,
  }) {
    return SalesOrderItemModel(
      productId: productId ?? this.productId,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      hsn: hsn ?? this.hsn,
      qty: qty ?? this.qty,
      rate: rate ?? this.rate,
      discountPercent: discountPercent ?? this.discountPercent,
      gstRate: gstRate ?? this.gstRate,
      explicitTotal: explicitTotal ?? this.explicitTotal,
    );
  }

  factory SalesOrderItemModel.fromJson(Map<String, dynamic> json) {
    final pId = _pickString(json, ['product_id', 'productId', 'item_id', 'id']);
    final name = _pickString(json, ['name', 'product_name', 'productName', 'title'], 'Item');
    final sku = _pickString(json, ['sku', 'product_code', 'code']);
    final hsn = _pickString(json, ['hsn', 'hsn_code', 'sac']);
    final qty = _parseNum(json['qty'] ?? json['quantity'], 1.0);
    final rate = _parseNum(json['rate'] ?? json['price'] ?? json['unit_price'], 0.0);
    final gst = _parseNum(json['gst_rate'] ?? json['gstRate'] ?? json['tax_rate'] ?? json['taxRate'], 18.0);
    final disc = _parseNum(json['discount_percent'] ?? json['discountPercent'] ?? json['discount'], 0.0);
    final total = json['total'] != null
        ? _parseNum(json['total'])
        : (json['line_total'] != null ? _parseNum(json['line_total']) : null);

    return SalesOrderItemModel(
      productId: pId.isEmpty ? null : pId,
      name: name,
      sku: sku,
      hsn: hsn,
      qty: qty <= 0 ? 1.0 : qty,
      rate: rate,
      discountPercent: disc,
      gstRate: gst,
      explicitTotal: total,
    );
  }

  Map<String, dynamic> toJson() {
    final parsedId = productId != null ? int.tryParse(productId!) : null;
    return {
      if (productId != null && productId!.isNotEmpty) 'product_id': parsedId ?? productId,
      'name': name,
      if (sku.isNotEmpty) 'sku': sku,
      if (hsn.isNotEmpty) 'hsn': hsn,
      'quantity': qty,
      'qty': qty,
      'price': double.parse(rate.toStringAsFixed(2)),
      'rate': double.parse(rate.toStringAsFixed(2)),
      'gst': gstRate,
      'gst_rate': gstRate,
      'discount': discountPercent,
      if (discountPercent > 0) 'discount_percent': discountPercent,
      'total': double.parse(calculatedTotal.toStringAsFixed(2)),
    };
  }
}

@immutable
class SalesOrderModel {
  final String id;
  final String orderNumber;
  final String? customerId;
  final String customerName;
  final String customerPhone;
  final String customerGstin;
  final String billingAddress;
  final String shippingAddress;
  final DateTime? orderDate;
  final DateTime? deliveryDate;
  final String rawOrderDate;
  final String rawDeliveryDate;
  final String status;
  final double subtotal;
  final double taxTotal;
  final double grandTotal;
  final double advanceAmount;
  final double shippingCharge;
  final String notes;
  final String? branchId;
  final String? convertedInvoiceId;
  final String? convertedInvoiceNumber;
  final List<SalesOrderItemModel> items;

  const SalesOrderModel({
    required this.id,
    required this.orderNumber,
    this.customerId,
    required this.customerName,
    this.customerPhone = '',
    this.customerGstin = '',
    this.billingAddress = '',
    this.shippingAddress = '',
    this.orderDate,
    this.deliveryDate,
    this.rawOrderDate = '',
    this.rawDeliveryDate = '',
    required this.status,
    required this.subtotal,
    required this.taxTotal,
    required this.grandTotal,
    this.advanceAmount = 0.0,
    this.shippingCharge = 0.0,
    this.notes = '',
    this.branchId,
    this.convertedInvoiceId,
    this.convertedInvoiceNumber,
    this.items = const [],
  });

  String get normalizedStatus => status.trim().toLowerCase();

  bool get isConverted =>
      normalizedStatus == 'converted' ||
      normalizedStatus == 'invoiced' ||
      (convertedInvoiceNumber != null && convertedInvoiceNumber!.isNotEmpty) ||
      (convertedInvoiceId != null && convertedInvoiceId!.isNotEmpty);

  bool get isCancelled =>
      normalizedStatus == 'cancelled' || normalizedStatus == 'canceled';

  bool get isDelivered =>
      normalizedStatus == 'delivered' || normalizedStatus == 'completed';

  bool get isConfirmed =>
      normalizedStatus == 'confirmed' ||
      normalizedStatus == 'approved' ||
      normalizedStatus == 'processing' ||
      normalizedStatus == 'shipped';

  bool get isPending =>
      normalizedStatus == 'pending' ||
      normalizedStatus == 'draft' ||
      (!isCancelled && !isDelivered && !isConverted && !isConfirmed);

  bool get isActive => !isCancelled && !isConverted && !isDelivered;

  bool isDelayed([DateTime? referenceDate]) {
    if (isCancelled || isDelivered || isConverted || deliveryDate == null) {
      return false;
    }
    final today = _dateOnly(referenceDate ?? DateTime.now());
    return _dateOnly(deliveryDate!).isBefore(today);
  }

  String get displayStatus {
    final s = normalizedStatus;
    if (s.isEmpty) return 'Pending';
    return s[0].toUpperCase() + s.substring(1);
  }

  SalesOrderModel copyWith({
    String? id,
    String? orderNumber,
    String? customerId,
    String? customerName,
    String? customerPhone,
    String? customerGstin,
    String? billingAddress,
    String? shippingAddress,
    DateTime? orderDate,
    DateTime? deliveryDate,
    String? rawOrderDate,
    String? rawDeliveryDate,
    String? status,
    double? subtotal,
    double? taxTotal,
    double? grandTotal,
    double? advanceAmount,
    double? shippingCharge,
    String? notes,
    String? branchId,
    String? convertedInvoiceId,
    String? convertedInvoiceNumber,
    List<SalesOrderItemModel>? items,
  }) {
    return SalesOrderModel(
      id: id ?? this.id,
      orderNumber: orderNumber ?? this.orderNumber,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      customerGstin: customerGstin ?? this.customerGstin,
      billingAddress: billingAddress ?? this.billingAddress,
      shippingAddress: shippingAddress ?? this.shippingAddress,
      orderDate: orderDate ?? this.orderDate,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      rawOrderDate: rawOrderDate ?? this.rawOrderDate,
      rawDeliveryDate: rawDeliveryDate ?? this.rawDeliveryDate,
      status: status ?? this.status,
      subtotal: subtotal ?? this.subtotal,
      taxTotal: taxTotal ?? this.taxTotal,
      grandTotal: grandTotal ?? this.grandTotal,
      advanceAmount: advanceAmount ?? this.advanceAmount,
      shippingCharge: shippingCharge ?? this.shippingCharge,
      notes: notes ?? this.notes,
      branchId: branchId ?? this.branchId,
      convertedInvoiceId: convertedInvoiceId ?? this.convertedInvoiceId,
      convertedInvoiceNumber: convertedInvoiceNumber ?? this.convertedInvoiceNumber,
      items: items ?? this.items,
    );
  }

  factory SalesOrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = extractSalesOrderJsonList(json['items']);
    final parsedItems = rawItems.map(SalesOrderItemModel.fromJson).toList();

    final computedSub = parsedItems.fold<double>(0.0, (s, e) => s + e.taxableAmount);
    final computedTax = parsedItems.fold<double>(0.0, (s, e) => s + e.gstAmount);
    final computedGrand = parsedItems.fold<double>(0.0, (s, e) => s + e.calculatedTotal);

    final subtotal = json['subtotal'] != null ? _parseNum(json['subtotal']) : computedSub;
    final taxTotal = json['tax_total'] != null
        ? _parseNum(json['tax_total'])
        : (json['taxTotal'] != null ? _parseNum(json['taxTotal']) : computedTax);
    final shipping = _parseNum(json['shipping_charge'] ?? json['shippingCharge']);
    final grandTotal = json['grand_total'] != null
        ? _parseNum(json['grand_total'])
        : (json['grandTotal'] != null
            ? _parseNum(json['grandTotal'])
            : (json['total'] != null ? _parseNum(json['total']) : computedGrand + shipping));

    final customerObj = json['customer'] is Map
        ? Map<String, dynamic>.from(json['customer'] as Map)
        : const <String, dynamic>{};

    final id = _pickString(json, ['id', 'order_id', 'orderId']);
    final orderNo = _pickString(
      json,
      ['order_number', 'orderNumber', 'order_no', 'number'],
      id.isNotEmpty ? 'SO-$id' : 'SO',
    );
    final custId = _pickString(json, ['customer_id', 'customerId']) .isNotEmpty
        ? _pickString(json, ['customer_id', 'customerId'])
        : _pickString(customerObj, ['id', 'customer_id']);
    final custName = _pickString(
      json,
      ['customer_name', 'customerName', 'client_name'],
      _pickString(customerObj, ['name', 'customer_name', 'company_name'], 'Customer'),
    );

    final oDateStr = _pickString(json, ['order_date', 'orderDate', 'created_at', 'date']);
    final dDateStr = _pickString(json, ['delivery_date', 'deliveryDate', 'due_date', 'dueDate']);

    return SalesOrderModel(
      id: id,
      orderNumber: orderNo,
      customerId: custId.isEmpty ? null : custId,
      customerName: custName,
      customerPhone: _pickString(
        json,
        ['customer_phone', 'phone', 'mobile'],
        _pickString(customerObj, ['phone', 'mobile']),
      ),
      customerGstin: _pickString(
        json,
        ['customer_gstin', 'gstin', 'gst'],
        _pickString(customerObj, ['gstin', 'gst']),
      ),
      billingAddress: _pickString(
        json,
        ['billing_address', 'billingAddress'],
        _pickString(customerObj, ['billing_address', 'address']),
      ),
      shippingAddress: _pickString(
        json,
        ['shipping_address', 'shippingAddress'],
        _pickString(customerObj, ['shipping_address', 'address']),
      ),
      orderDate: _parseDate(oDateStr),
      deliveryDate: _parseDate(dDateStr),
      rawOrderDate: oDateStr,
      rawDeliveryDate: dDateStr,
      status: _pickString(json, ['status'], 'pending'),
      subtotal: subtotal,
      taxTotal: taxTotal,
      grandTotal: grandTotal,
      advanceAmount: _parseNum(json['advance_amount'] ?? json['advanceAmount'] ?? json['advance']),
      shippingCharge: shipping,
      notes: _pickString(json, ['notes', 'note', 'remarks']),
      branchId: _pickString(json, ['branch_id', 'branchId']).isEmpty
          ? null
          : _pickString(json, ['branch_id', 'branchId']),
      convertedInvoiceId: _pickString(json, ['invoice_id', 'invoiceId', 'converted_invoice_id']).isEmpty
          ? null
          : _pickString(json, ['invoice_id', 'invoiceId', 'converted_invoice_id']),
      convertedInvoiceNumber:
          _pickString(json, ['invoice_number', 'invoiceNumber', 'converted_invoice_number']).isEmpty
              ? null
              : _pickString(json, ['invoice_number', 'invoiceNumber', 'converted_invoice_number']),
      items: parsedItems,
    );
  }

  Map<String, dynamic> toApiPayload({String? activeBranchId}) {
    final parsedCustId = customerId != null ? int.tryParse(customerId!) : null;
    final effectiveBranch = branchId ?? activeBranchId;
    final parsedBranch = effectiveBranch != null ? int.tryParse(effectiveBranch) : null;
    final totalDiscount = items.fold<double>(0.0, (sum, i) => sum + i.discountAmount);
    final pendingAmount = (grandTotal - advanceAmount).clamp(0.0, double.infinity);

    return {
      if (customerId != null && customerId!.isNotEmpty)
        'customer_id': parsedCustId ?? customerId,
      'customer': customerName,
      'customer_name': customerName,
      'order_number': orderNumber,
      if (rawOrderDate.isNotEmpty) 'date': rawOrderDate,
      if (rawOrderDate.isNotEmpty) 'order_date': rawOrderDate,
      if (rawDeliveryDate.isNotEmpty) 'delivery_date': rawDeliveryDate,
      'status': normalizedStatus.isEmpty ? 'Draft' : status,
      'subtotal': double.parse(subtotal.toStringAsFixed(2)),
      'total_discount': double.parse(totalDiscount.toStringAsFixed(2)),
      'total_tax': double.parse(taxTotal.toStringAsFixed(2)),
      'tax_total': double.parse(taxTotal.toStringAsFixed(2)),
      'grand_total': double.parse(grandTotal.toStringAsFixed(2)),
      'advance_amount': double.parse(advanceAmount.toStringAsFixed(2)),
      'pending_amount': double.parse(pendingAmount.toStringAsFixed(2)),
      'shipping_charge': double.parse(shippingCharge.toStringAsFixed(2)),
      if (notes.isNotEmpty) 'notes': notes,
      if (effectiveBranch != null && effectiveBranch.isNotEmpty)
        'branch_id': parsedBranch ?? effectiveBranch,
      'customer_phone': customerPhone,
      if (customerPhone.isNotEmpty) 'phone': customerPhone,
      'customer_gstin': customerGstin,
      if (customerGstin.isNotEmpty) 'gstin': customerGstin,
      'billing_address': billingAddress,
      'shipping_address': shippingAddress,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }
}

@immutable
class SalesOrderCustomerModel {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String gstin;
  final String billingAddress;
  final String shippingAddress;

  const SalesOrderCustomerModel({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.gstin = '',
    this.billingAddress = '',
    this.shippingAddress = '',
  });

  factory SalesOrderCustomerModel.fromJson(Map<String, dynamic> json) {
    final id = _pickString(json, ['id', 'customer_id', 'customerId']);
    final name = _pickString(
      json,
      ['name', 'customer_name', 'customerName', 'company_name', 'full_name'],
      'Unnamed Customer',
    );
    final addr = _pickString(json, ['billing_address', 'address', 'location']);
    return SalesOrderCustomerModel(
      id: id,
      name: name,
      phone: _pickString(json, ['phone', 'mobile', 'contact_phone']),
      email: _pickString(json, ['email']),
      gstin: _pickString(json, ['gstin', 'gst_number', 'tax_id']),
      billingAddress: addr,
      shippingAddress: _pickString(json, ['shipping_address'], addr),
    );
  }
}

@immutable
class SalesOrderProductModel {
  final String id;
  final String name;
  final String sku;
  final String hsn;
  final double sellingPrice;
  final double gstRate;
  final double stockQty;
  final String unit;

  const SalesOrderProductModel({
    required this.id,
    required this.name,
    this.sku = '',
    this.hsn = '',
    required this.sellingPrice,
    this.gstRate = 18.0,
    this.stockQty = 0.0,
    this.unit = 'pcs',
  });

  factory SalesOrderProductModel.fromJson(Map<String, dynamic> json) {
    return SalesOrderProductModel(
      id: _pickString(json, ['id', 'product_id', 'productId']),
      name: _pickString(json, ['name', 'product_name', 'title'], 'Product'),
      sku: _pickString(json, ['sku', 'product_code', 'code']),
      hsn: _pickString(json, ['hsn', 'hsn_code', 'sac']),
      sellingPrice: _parseNum(
        json['selling_price'] ??
            json['sellingPrice'] ??
            json['price'] ??
            json['sale_price'] ??
            json['rate'] ??
            json['mrp'],
      ),
      gstRate: _parseNum(
        json['gst_rate'] ?? json['gstRate'] ?? json['tax_rate'] ?? json['taxRate'],
        18.0,
      ),
      stockQty: _parseNum(
        json['stock'] ?? json['stock_qty'] ?? json['quantity'] ?? json['available_qty'],
      ),
      unit: _pickString(json, ['unit', 'uom'], 'pcs'),
    );
  }
}

@immutable
class SalesOrderConversionResult {
  final String orderId;
  final String invoiceId;
  final String invoiceNumber;
  final String status;
  final String message;

  const SalesOrderConversionResult({
    required this.orderId,
    required this.invoiceId,
    required this.invoiceNumber,
    required this.status,
    required this.message,
  });

  factory SalesOrderConversionResult.fromJson(
    Map<String, dynamic> json, {
    required String fallbackOrderId,
    String fallbackMessage = 'Order converted to invoice successfully.',
  }) {
    return SalesOrderConversionResult(
      orderId: _pickString(json, ['order_id', 'orderId'], fallbackOrderId),
      invoiceId: _pickString(json, ['invoice_id', 'invoiceId', 'id']),
      invoiceNumber: _pickString(json, ['invoice_number', 'invoiceNumber', 'number']),
      status: _pickString(json, ['status'], 'converted'),
      message: _pickString(json, ['message'], fallbackMessage),
    );
  }
}

@immutable
class TopCustomerOrderContribution {
  final String customerName;
  final int ordersCount;
  final double totalValue;
  final double sharePercent;

  const TopCustomerOrderContribution({
    required this.customerName,
    required this.ordersCount,
    required this.totalValue,
    required this.sharePercent,
  });
}

@immutable
class SalesOrderReportSummary {
  final int pendingOrdersCount;
  final double pendingOrdersValue;
  final List<SalesOrderModel> pendingOrders;
  final int delayedOrdersCount;
  final double delayedOrdersValue;
  final List<SalesOrderModel> delayedOrders;
  final int cancelledOrdersCount;
  final double cancelledOrdersValue;
  final List<SalesOrderModel> cancelledOrders;
  final int totalOrdersCount;
  final int fulfilledOrConvertedCount;
  final double fulfillmentEfficiencyPercent;
  final List<TopCustomerOrderContribution> topCustomers;

  const SalesOrderReportSummary({
    required this.pendingOrdersCount,
    required this.pendingOrdersValue,
    required this.pendingOrders,
    required this.delayedOrdersCount,
    required this.delayedOrdersValue,
    required this.delayedOrders,
    required this.cancelledOrdersCount,
    required this.cancelledOrdersValue,
    required this.cancelledOrders,
    required this.totalOrdersCount,
    required this.fulfilledOrConvertedCount,
    required this.fulfillmentEfficiencyPercent,
    required this.topCustomers,
  });

  factory SalesOrderReportSummary.fromOrders(
    List<SalesOrderModel> orders, {
    DateTime? now,
  }) {
    final pending = <SalesOrderModel>[];
    final delayed = <SalesOrderModel>[];
    final cancelled = <SalesOrderModel>[];
    int fulfilled = 0;

    final customerTotals = <String, double>{};
    final customerCounts = <String, int>{};
    double activeOrderVolume = 0.0;

    for (final order in orders) {
      if (order.isCancelled) {
        cancelled.add(order);
        continue;
      }

      if (order.isPending || order.isConfirmed) {
        pending.add(order);
      }
      if (order.isDelayed(now)) {
        delayed.add(order);
      }
      if (order.isDelivered || order.isConverted) {
        fulfilled++;
      }

      final custKey = order.customerName.trim().isEmpty
          ? 'Walk-in Customer'
          : order.customerName.trim();
      customerTotals[custKey] = (customerTotals[custKey] ?? 0.0) + order.grandTotal;
      customerCounts[custKey] = (customerCounts[custKey] ?? 0) + 1;
      activeOrderVolume += order.grandTotal;
    }

    final totalCount = orders.length;
    final denominator = totalCount - cancelled.length;
    final efficiency = denominator > 0
        ? (fulfilled / denominator) * 100.0
        : 0.0;

    final topList = customerTotals.entries.map((entry) {
      final share = activeOrderVolume > 0
          ? (entry.value / activeOrderVolume) * 100.0
          : 0.0;
      return TopCustomerOrderContribution(
        customerName: entry.key,
        ordersCount: customerCounts[entry.key] ?? 0,
        totalValue: entry.value,
        sharePercent: share,
      );
    }).toList()
      ..sort((a, b) => b.totalValue.compareTo(a.totalValue));

    return SalesOrderReportSummary(
      pendingOrdersCount: pending.length,
      pendingOrdersValue: pending.fold(0.0, (s, o) => s + o.grandTotal),
      pendingOrders: pending,
      delayedOrdersCount: delayed.length,
      delayedOrdersValue: delayed.fold(0.0, (s, o) => s + o.grandTotal),
      delayedOrders: delayed,
      cancelledOrdersCount: cancelled.length,
      cancelledOrdersValue: cancelled.fold(0.0, (s, o) => s + o.grandTotal),
      cancelledOrders: cancelled,
      totalOrdersCount: totalCount,
      fulfilledOrConvertedCount: fulfilled,
      fulfillmentEfficiencyPercent: efficiency,
      topCustomers: topList.take(5).toList(),
    );
  }
}

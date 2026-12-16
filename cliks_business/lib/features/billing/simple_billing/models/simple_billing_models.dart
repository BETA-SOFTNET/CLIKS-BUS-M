String _sbStr(dynamic val, {String fallback = ''}) {
  if (val == null) return fallback;
  final s = val.toString().trim();
  return s.isEmpty ? fallback : s;
}

double _sbNum(dynamic val, {double fallback = 0.0}) {
  if (val == null) return fallback;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString().trim()) ?? fallback;
}

int _sbInt(dynamic val, {int fallback = 0}) {
  if (val == null) return fallback;
  if (val is int) return val;
  if (val is num) return val.toInt();
  return int.tryParse(val.toString().trim()) ?? fallback;
}

class SimpleBillingProductModel {
  final String id;
  final String name;
  final String sku;
  final String barcode;
  final double sellingPrice;
  final double gstRate;
  final int stockQuantity;
  final String unit;
  final String imageUrl;
  final String category;

  const SimpleBillingProductModel({
    required this.id,
    required this.name,
    this.sku = '',
    this.barcode = '',
    required this.sellingPrice,
    this.gstRate = 0,
    this.stockQuantity = 0,
    this.unit = 'PCS',
    this.imageUrl = '',
    this.category = 'General',
  });

  factory SimpleBillingProductModel.fromJson(Map<String, dynamic> json) {
    final rawCat = json['category'];
    final catName = rawCat is Map
        ? _sbStr(rawCat['category_name'] ?? rawCat['name'], fallback: 'General')
        : _sbStr(json['category_name'] ?? rawCat, fallback: 'General');
    return SimpleBillingProductModel(
      id: _sbStr(json['id'] ?? json['product_id']),
      name: _sbStr(json['name'] ?? json['product_name'], fallback: 'Unnamed Product'),
      sku: _sbStr(json['sku']),
      barcode: _sbStr(json['barcode']),
      sellingPrice: _sbNum(
        json['selling_price'] ?? json['sellingPrice'] ?? json['price'] ?? json['rate'],
      ),
      gstRate: _sbNum(json['gst_rate'] ?? json['gstRate'] ?? json['tax_rate']),
      stockQuantity: _sbInt(
        json['stock_quantity'] ?? json['stockQuantity'] ?? json['stock'] ?? json['quantity'],
      ),
      unit: _sbStr(json['unit'], fallback: 'PCS'),
      imageUrl: _sbStr(json['image_url'] ?? json['imageUrl']),
      category: catName,
    );
  }
}

class SimpleBillingCustomerModel {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String gstin;

  const SimpleBillingCustomerModel({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.gstin = '',
  });

  factory SimpleBillingCustomerModel.fromJson(Map<String, dynamic> json) {
    return SimpleBillingCustomerModel(
      id: _sbStr(json['id'] ?? json['customer_id']),
      name: _sbStr(json['name'] ?? json['customer_name'], fallback: 'Customer'),
      phone: _sbStr(json['phone'] ?? json['mobile']),
      email: _sbStr(json['email']),
      gstin: _sbStr(json['gstin']),
    );
  }
}

class SimpleBillingCartItemModel {
  final String? productId;
  final String name;
  final int qty;
  final double rate;
  final double gstRate;
  final String unit;
  final bool isCustom;

  const SimpleBillingCartItemModel({
    this.productId,
    required this.name,
    required this.qty,
    required this.rate,
    this.gstRate = 0.0,
    this.unit = 'PCS',
    this.isCustom = false,
  });

  double get lineSubtotal => rate * qty;
  double get lineGst => lineSubtotal * (gstRate / 100.0);
  double get lineTotal => lineSubtotal + lineGst;

  SimpleBillingCartItemModel copyWith({
    String? productId,
    String? name,
    int? qty,
    double? rate,
    double? gstRate,
    String? unit,
    bool? isCustom,
  }) {
    return SimpleBillingCartItemModel(
      productId: productId ?? this.productId,
      name: name ?? this.name,
      qty: qty ?? this.qty,
      rate: rate ?? this.rate,
      gstRate: gstRate ?? this.gstRate,
      unit: unit ?? this.unit,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  factory SimpleBillingCartItemModel.fromJson(Map<String, dynamic> json) {
    final pidRaw = json['product_id'] ?? json['productId'];
    final pid = pidRaw?.toString().trim();
    final q = _sbInt(json['qty'] ?? json['quantity'], fallback: 1);
    return SimpleBillingCartItemModel(
      productId: (pid == null || pid.isEmpty) ? null : pid,
      name: _sbStr(json['name'] ?? json['product_name'], fallback: 'Item'),
      qty: q < 1 ? 1 : q,
      rate: _sbNum(json['rate'] ?? json['price'] ?? json['selling_price']),
      gstRate: _sbNum(json['gst_rate'] ?? json['gstRate']),
      unit: _sbStr(json['unit'], fallback: 'PCS'),
      isCustom: json['is_custom'] == true || pid == null || pid.isEmpty,
    );
  }

  Map<String, dynamic> toApiJson() {
    final normalizedPid = productId != null && productId!.isNotEmpty
        ? (int.tryParse(productId!) ?? productId)
        : null;
    return {
      'product_id': ?normalizedPid,
      'name': name,
      'qty': qty,
      'rate': double.parse(rate.toStringAsFixed(2)),
      'gst_rate': double.parse(gstRate.toStringAsFixed(2)),
      'unit': unit,
      if (isCustom || normalizedPid == null) 'is_custom': true,
      'total': double.parse(lineTotal.toStringAsFixed(2)),
    };
  }
}

class SimpleBillingHeldCartModel {
  final String id;
  final String label;
  final String? customerId;
  final String? customerName;
  final List<SimpleBillingCartItemModel> items;
  final DateTime createdAt;

  const SimpleBillingHeldCartModel({
    required this.id,
    required this.label,
    this.customerId,
    this.customerName,
    required this.items,
    required this.createdAt,
  });

  int get totalQty => items.fold<int>(0, (s, i) => s + i.qty);
  double get totalAmount => items.fold<double>(0.0, (s, i) => s + i.lineTotal);

  factory SimpleBillingHeldCartModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['cart'];
    final parsed = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => SimpleBillingCartItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <SimpleBillingCartItemModel>[];
    return SimpleBillingHeldCartModel(
      id: _sbStr(json['id']),
      label: _sbStr(
        json['label'] ?? json['name'] ?? json['title'],
        fallback: 'Held Bill',
      ),
      customerId: json['customer_id']?.toString(),
      customerName: json['customer_name']?.toString(),
      items: parsed,
      createdAt: DateTime.tryParse(_sbStr(json['created_at'] ?? json['createdAt'])) ??
          DateTime.now(),
    );
  }
}

class SimpleBillingSessionModel {
  final List<SimpleBillingCartItemModel> items;
  final String? customerId;

  const SimpleBillingSessionModel({
    this.items = const [],
    this.customerId,
  });

  factory SimpleBillingSessionModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['cart'];
    final parsed = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => SimpleBillingCartItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <SimpleBillingCartItemModel>[];
    return SimpleBillingSessionModel(
      items: parsed,
      customerId: json['customer_id']?.toString(),
    );
  }
}

class SimpleBillingRecordModel {
  final String id;
  final String billNo;
  final String? customerId;
  final String customerName;
  final String customerPhone;
  final DateTime billDate;
  final String formattedDate;
  final String paymentMode;
  final double subtotal;
  final double taxTotal;
  final double grandTotal;
  final int parsedTotalQuantity;
  final List<SimpleBillingCartItemModel> items;

  const SimpleBillingRecordModel({
    required this.id,
    required this.billNo,
    this.customerId,
    required this.customerName,
    this.customerPhone = '',
    required this.billDate,
    this.formattedDate = '',
    required this.paymentMode,
    required this.subtotal,
    required this.taxTotal,
    required this.grandTotal,
    this.parsedTotalQuantity = 0,
    this.items = const [],
  });

  int get totalQty => items.isNotEmpty
      ? items.fold<int>(0, (s, i) => s + i.qty)
      : parsedTotalQuantity;

  bool get isSubmittedBill => items.isNotEmpty || totalQty > 0 || grandTotal > 0;

  factory SimpleBillingRecordModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['bill_items'] ?? json['products'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => SimpleBillingCartItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <SimpleBillingCartItemModel>[];
    final itemsSub = items.fold<double>(0.0, (s, i) => s + i.lineSubtotal);
    final itemsTax = items.fold<double>(0.0, (s, i) => s + i.lineGst);
    final parsedSub = _sbNum(json['subtotal']);
    final sub = parsedSub > 0 ? parsedSub : itemsSub;
    final parsedTax = _sbNum(json['tax_total'] ?? json['gst_amount']);
    final tax = parsedTax > 0 ? parsedTax : itemsTax;
    final parsedGrand = _sbNum(
      json['grand_total'] ?? json['grandTotal'] ?? json['total_amount'] ?? json['total'],
    );
    final grand = parsedGrand > 0 ? parsedGrand : (sub + tax);

    return SimpleBillingRecordModel(
      id: _sbStr(json['id']),
      billNo: _sbStr(
        json['bill_no'] ?? json['billNo'] ?? json['billingOrder'] ?? json['order_number'],
        fallback: _sbStr(json['id']),
      ),
      customerId: (json['customer_id'] ?? json['customerId'])?.toString(),
      customerName: _sbStr(
        json['customer_name'] ?? json['customerName'],
        fallback: 'Walk-in Customer',
      ),
      customerPhone: _sbStr(json['customer_phone'] ?? json['customerPhone']),
      billDate: DateTime.tryParse(
            _sbStr(json['bill_date'] ?? json['date'] ?? json['created_at'] ?? json['createdAt']),
          ) ??
          DateTime.now(),
      formattedDate: _sbStr(json['formattedDate'] ?? json['formatted_date']),
      paymentMode: _sbStr(json['payment_mode'] ?? json['paymentMode'], fallback: 'Cash'),
      subtotal: sub,
      taxTotal: tax,
      grandTotal: grand,
      parsedTotalQuantity: _sbInt(json['totalQuantity'] ?? json['total_quantity']),
      items: items,
    );
  }
}

class SimpleBillingSummaryModel {
  final int totalBills;
  final int totalItemsSold;
  final double totalBillingRevenue;

  const SimpleBillingSummaryModel({
    this.totalBills = 0,
    this.totalItemsSold = 0,
    this.totalBillingRevenue = 0.0,
  });
}

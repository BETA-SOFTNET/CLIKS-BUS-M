class PosProductModel {
  final String id;
  final String name;
  final String sku;
  final String barcode;
  final String category;
  final double sellingPrice;
  final double purchasePrice;
  final double gstRate;
  final int stockQuantity;
  final String imageUrl;
  final String unit;
  final String hsn;

  const PosProductModel({
    required this.id,
    required this.name,
    required this.sku,
    required this.barcode,
    required this.category,
    required this.sellingPrice,
    this.purchasePrice = 0,
    required this.gstRate,
    required this.stockQuantity,
    this.imageUrl = '',
    this.unit = 'PCS',
    this.hsn = '',
  });

  factory PosProductModel.fromJson(Map<String, dynamic> json) {
    final rawCat = json['category'];
    String catName = '';
    if (rawCat is Map) {
      catName = _str(rawCat['category_name'] ?? rawCat['name']);
    } else {
      catName = _str(json['category_name'] ?? rawCat);
    }

    return PosProductModel(
      id: _str(json['id'] ?? json['product_id'] ?? json['productId']),
      name: _str(json['name'] ?? json['product_name']),
      sku: _str(json['sku']),
      barcode: _str(json['barcode']),
      category: catName,
      sellingPrice: _num(
        json['selling_price'] ?? json['sellingPrice'] ?? json['price'] ?? json['rate'],
      ),
      purchasePrice: _num(json['purchase_price'] ?? json['purchasePrice']),
      gstRate: _num(json['gst_rate'] ?? json['gstRate'] ?? json['tax_rate']),
      stockQuantity: _int(
        json['stock_quantity'] ??
            json['stockQuantity'] ??
            json['quantity'] ??
            json['stock'],
      ),
      imageUrl: _str(json['image_url'] ?? json['imageUrl']),
      unit: _str(json['unit'], fallback: 'PCS'),
      hsn: _str(json['hsn'] ?? json['hsn_code']),
    );
  }

  PosProductModel copyWith({int? stockQuantity}) {
    return PosProductModel(
      id: id,
      name: name,
      sku: sku,
      barcode: barcode,
      category: category,
      sellingPrice: sellingPrice,
      purchasePrice: purchasePrice,
      gstRate: gstRate,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      imageUrl: imageUrl,
      unit: unit,
      hsn: hsn,
    );
  }
}

class PosPaginatedProducts {
  final List<PosProductModel> products;
  final int total;
  final int page;
  final int limit;

  const PosPaginatedProducts({
    required this.products,
    required this.total,
    required this.page,
    required this.limit,
  });
}

class PosCategoryModel {
  final String id;
  final String name;
  final String imageUrl;

  const PosCategoryModel({
    required this.id,
    required this.name,
    this.imageUrl = '',
  });

  factory PosCategoryModel.fromJson(Map<String, dynamic> json) {
    return PosCategoryModel(
      id: _str(json['id'] ?? json['category_id']),
      name: _str(json['category_name'] ?? json['name']),
      imageUrl: _str(json['image_url'] ?? json['imageUrl']),
    );
  }
}

class PosWarehouseModel {
  final String id;
  final String name;
  final String code;
  final String location;

  const PosWarehouseModel({
    required this.id,
    required this.name,
    this.code = '',
    this.location = '',
  });

  factory PosWarehouseModel.fromJson(Map<String, dynamic> json) {
    return PosWarehouseModel(
      id: _str(json['id'] ?? json['warehouse_id']),
      name: _str(json['name'] ?? json['warehouse_name'] ?? json['title']),
      code: _str(json['code'] ?? json['warehouse_code']),
      location: _str(json['location'] ?? json['city'] ?? json['address']),
    );
  }
}

class PosCustomerModel {
  final String id;
  final String custCode;
  final String name;
  final String phone;
  final String email;
  final String bnxmail;
  final String gstin;
  final String address;
  final int pointsBalance;
  final double creditLimit;
  final double outstandingBalance;
  final double lifetimeSpend;
  final String tierName;

  const PosCustomerModel({
    required this.id,
    required this.custCode,
    required this.name,
    this.phone = '',
    this.email = '',
    this.bnxmail = '',
    this.gstin = '',
    this.address = '',
    this.pointsBalance = 0,
    this.creditLimit = 0,
    this.outstandingBalance = 0,
    this.lifetimeSpend = 0,
    this.tierName = '',
  });

  factory PosCustomerModel.fromJson(Map<String, dynamic> json) {
    final idStr = _str(json['id'] ?? json['customer_id']);
    return PosCustomerModel(
      id: idStr,
      custCode: _str(
        json['customer_code'] ?? json['cust_code'],
        fallback: idStr.isNotEmpty ? 'CUST-$idStr' : '',
      ),
      name: _str(json['name'] ?? json['customer_name']),
      phone: _str(json['phone'] ?? json['mobile']),
      email: _str(json['email']),
      bnxmail: _str(json['bnxmail'] ?? json['bnx_mail']),
      gstin: _str(json['gstin']),
      address: _str(json['address']),
      pointsBalance: _int(
        json['points_balance'] ??
            json['pointsBalance'] ??
            json['loyalty_points'] ??
            json['loyaltyPoints'] ??
            json['current_points'] ??
            json['currentPoints'] ??
            json['available_points'] ??
            json['availablePoints'] ??
            json['balance'] ??
            json['points'] ??
            json['reward_points'] ??
            json['rewardPoints'],
      ),
      creditLimit: _num(json['credit_limit'] ?? json['creditLimit']),
      outstandingBalance: _num(
        json['outstanding_balance'] ??
            json['credit_held'] ??
            json['balance'] ??
            json['opening_balance'],
      ),
      lifetimeSpend: _num(
        json['lifetime_spend'] ??
            json['lifetimeSpend'] ??
            json['total_spent'] ??
            json['total_purchased'],
      ),
      tierName: _str(json['tier'] ?? json['vip_tier'] ?? json['membership_tier']),
    );
  }
}

class PosLoyaltyTier {
  final String id;
  final String name;
  final double minSpend;
  final double multiplier;

  const PosLoyaltyTier({
    required this.id,
    required this.name,
    this.minSpend = 0,
    this.multiplier = 1.0,
  });

  factory PosLoyaltyTier.fromJson(Map<String, dynamic> json) {
    return PosLoyaltyTier(
      id: _str(json['id']),
      name: _str(json['name']),
      minSpend: _num(json['min_spend'] ?? json['minSpend']),
      multiplier: _num(json['multiplier'], fallback: 1.0),
    );
  }
}

class PosLoyaltySettingsModel {
  final bool enabled;
  final double pointValue;
  final int minRedeemPoints;
  final double maxClaimPercent;
  final double earnRatePerHundred;
  final double rsPer1Point;
  final int maxPointsPerOrder;
  final double minOrderSpend;
  final bool excludeTaxFromPoints;
  final bool roundDownPoints;
  final bool enableTiers;
  final List<PosLoyaltyTier> tierConfig;

  const PosLoyaltySettingsModel({
    this.enabled = false,
    this.pointValue = 1.0,
    this.minRedeemPoints = 0,
    this.maxClaimPercent = 100,
    this.earnRatePerHundred = 1,
    this.rsPer1Point = 100.0,
    this.maxPointsPerOrder = 5000,
    this.minOrderSpend = 0.0,
    this.excludeTaxFromPoints = true,
    this.roundDownPoints = true,
    this.enableTiers = false,
    this.tierConfig = const [],
  });

  double multiplierForCustomer(PosCustomerModel? customer) {
    if (!enableTiers || customer == null || tierConfig.isEmpty) return 1.0;
    final tName = customer.tierName.trim().toLowerCase();
    if (tName.isNotEmpty) {
      for (final t in tierConfig) {
        if (t.id.toLowerCase() == tName || t.name.toLowerCase() == tName) {
          return t.multiplier > 0 ? t.multiplier : 1.0;
        }
      }
    }
    final estSpend = customer.lifetimeSpend > 0
        ? customer.lifetimeSpend
        : (customer.pointsBalance * rsPer1Point);
    var best = 1.0;
    var bestMin = -1.0;
    for (final t in tierConfig) {
      if (estSpend >= t.minSpend && t.minSpend >= bestMin) {
        bestMin = t.minSpend;
        best = t.multiplier > 0 ? t.multiplier : 1.0;
      }
    }
    return best;
  }

  factory PosLoyaltySettingsModel.fromJson(Map<String, dynamic> json) {
    final rsPerPt = _num(
      json['loyaltyRsPer1Point'] ?? json['pointsPerRs'] ?? json['rs_per_point'],
      fallback: 0,
    );
    final earnRate = _num(
      json['earn_rate'] ?? json['points_per_100'] ?? json['earnRate'],
      fallback: rsPerPt > 0 ? (100.0 / rsPerPt) : 1.0,
    );
    return PosLoyaltySettingsModel(
      enabled: json['loyaltyEnabled'] == true ||
          json['loyalty'] == true ||
          json['is_active'] == true ||
          json['enabled'] == true ||
          json['program_enabled'] == true,
      pointValue: _num(
        json['pointValueCurrency'] ??
            json['point_value'] ??
            json['pointValue'] ??
            json['redemption_value'],
        fallback: 1.0,
      ),
      minRedeemPoints: _int(
        json['minPointsToRedeem'] ??
            json['min_redeem_points'] ??
            json['minRedeemPoints'],
      ),
      maxClaimPercent: _num(
        json['loyaltyMaxClaimPercent'] ??
            json['max_claim_percent'] ??
            json['maxClaimPercent'],
        fallback: 100,
      ),
      earnRatePerHundred: earnRate,
      rsPer1Point: rsPerPt > 0 ? rsPerPt : 100.0,
      maxPointsPerOrder: _int(
        json['maxPointsPerOrder'] ?? json['max_points_per_order'],
        fallback: 5000,
      ),
      minOrderSpend: _num(
        json['minOrderSpend'] ?? json['min_order_spend'],
      ),
      excludeTaxFromPoints:
          json['excludeTaxFromPoints'] ?? json['exclude_tax_from_points'] ?? true,
      roundDownPoints:
          json['roundDownPoints'] ?? json['round_down_points'] ?? true,
      enableTiers: json['enableTiers'] == true || json['enable_tiers'] == true,
      tierConfig: (json['tierConfig'] ?? json['tier_config']) is List
          ? ((json['tierConfig'] ?? json['tier_config']) as List)
              .whereType<Map>()
              .map((e) => PosLoyaltyTier.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class PosCartLineModel {
  final PosProductModel product;
  final int quantity;

  const PosCartLineModel({
    required this.product,
    required this.quantity,
  });

  double get lineSubtotal => product.sellingPrice * quantity;
  double get lineGst => lineSubtotal * (product.gstRate / 100.0);
  double get lineTotal => lineSubtotal + lineGst;

  Map<String, dynamic> toCheckoutJson({double discountRatio = 0}) {
    final normalizedId = int.tryParse(product.id) ?? product.id;
    final discountedBase = lineSubtotal * (1 - discountRatio);
    final tax = discountedBase * (product.gstRate / 100.0);
    return {
      'product_id': normalizedId,
      'name': product.name,
      'qty': quantity,
      'rate': product.sellingPrice,
      'gst_rate': product.gstRate,
      'total': double.parse((discountedBase + tax).toStringAsFixed(2)),
    };
  }

  Map<String, dynamic> toSessionJson() => {
        'product_id': int.tryParse(product.id) ?? product.id,
        'name': product.name,
        'sku': product.sku,
        'qty': quantity,
        'rate': product.sellingPrice,
        'gst_rate': product.gstRate,
      };
}

class PosHeldCartModel {
  final String id;
  final String label;
  final String? customerId;
  final String? customerName;
  final List<Map<String, dynamic>> rawItems;
  final DateTime createdAt;

  const PosHeldCartModel({
    required this.id,
    required this.label,
    this.customerId,
    this.customerName,
    required this.rawItems,
    required this.createdAt,
  });

  int get totalQty => rawItems.fold<int>(0, (sum, item) {
        final q = item['qty'] ?? item['quantity'] ?? 1;
        return sum + (q is num ? q.toInt() : (int.tryParse(q.toString()) ?? 1));
      });

  double get estimatedTotal => rawItems.fold<double>(0.0, (sum, item) {
        if (item['total'] != null) return sum + _num(item['total']);
        final q = item['qty'] ?? item['quantity'] ?? 1;
        final qty = q is num ? q.toInt() : (int.tryParse(q.toString()) ?? 1);
        final rate = _num(item['rate'] ?? item['price'] ?? item['selling_price']);
        return sum + (qty * rate);
      });

  factory PosHeldCartModel.fromJson(Map<String, dynamic> json) {
    final rawCart = json['cart'] ?? json['items'];
    final items = rawCart is List
        ? rawCart
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];
    return PosHeldCartModel(
      id: _str(json['id'] ?? json['session_id']),
      label: _str(
        json['label'] ??
            json['name'] ??
            json['title'] ??
            json['cart_name'] ??
            json['hold_name'],
        fallback: 'Held Cart',
      ),
      customerId: json['customer_id']?.toString(),
      customerName: json['customer_name']?.toString(),
      rawItems: items,
      createdAt:
          DateTime.tryParse(_str(json['created_at'])) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'name': label,
        if (customerId != null && customerId!.isNotEmpty) 'customer_id': customerId,
        if (customerName != null && customerName!.isNotEmpty)
          'customer_name': customerName,
        'cart': rawItems,
        'created_at': createdAt.toIso8601String(),
      };
}

class PosSessionModel {
  final List<Map<String, dynamic>> activeCart;
  final List<PosHeldCartModel> heldCarts;

  const PosSessionModel({
    this.activeCart = const [],
    this.heldCarts = const [],
  });

  factory PosSessionModel.fromJson(Map<String, dynamic> json) {
    final cartRaw = json['cart'];
    final heldRaw = json['held_carts'] ?? json['heldCarts'];
    return PosSessionModel(
      activeCart: cartRaw is List
          ? cartRaw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : const [],
      heldCarts: heldRaw is List
          ? heldRaw
              .whereType<Map>()
              .map((e) => PosHeldCartModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class PosOrderItemModel {
  final String productId;
  final String name;
  final int qty;
  final double rate;
  final double gstRate;
  final double total;

  const PosOrderItemModel({
    required this.productId,
    required this.name,
    required this.qty,
    required this.rate,
    required this.gstRate,
    required this.total,
  });

  factory PosOrderItemModel.fromJson(Map<String, dynamic> json) {
    final q = _int(json['qty'] ?? json['quantity'], fallback: 1);
    final r = _num(
      json['rate'] ?? json['price'] ?? json['unit_price'] ?? json['selling_price'],
    );
    final lineTotal = json['total'] ?? json['line_total'] ?? json['amount'];
    return PosOrderItemModel(
      productId: _str(json['product_id'] ?? json['productId']),
      name: _str(json['name'] ?? json['product_name'] ?? json['item_name']),
      qty: q,
      rate: r,
      gstRate: _num(json['gst_rate'] ?? json['gstRate'] ?? json['tax_rate']),
      total: lineTotal != null ? _num(lineTotal) : q * r,
    );
  }
}

class PosOrderModel {
  final String id;
  final String orderNumber;
  final String customerName;
  final double subtotal;
  final double taxTotal;
  final double discountAmount;
  final double grandTotal;
  final String paymentMode;
  final String status;
  final DateTime createdAt;
  final int loyaltyPointsEarned;
  final int loyaltyPointsRedeemed;
  final int? finalLoyaltyPoints;
  final List<PosOrderItemModel> items;

  const PosOrderModel({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    required this.subtotal,
    required this.taxTotal,
    required this.discountAmount,
    required this.grandTotal,
    required this.paymentMode,
    required this.status,
    required this.createdAt,
    this.loyaltyPointsEarned = 0,
    this.loyaltyPointsRedeemed = 0,
    this.finalLoyaltyPoints,
    this.items = const [],
  });

  factory PosOrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['order_items'] ?? json['line_items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => PosOrderItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <PosOrderItemModel>[];

    final custObj = json['customer'] is Map
        ? Map<String, dynamic>.from(json['customer'] as Map)
        : null;
    final itemsSum = items.fold<double>(0.0, (s, it) => s + it.total);
    final parsedSub = _num(
      json['subtotal'] ?? json['sub_total'] ?? json['taxable_amount'],
    );
    final sub = parsedSub > 0 ? parsedSub : itemsSum;
    final tax = _num(
      json['tax_total'] ??
          json['taxTotal'] ??
          json['gst_amount'] ??
          json['gstAmount'] ??
          json['total_gst'],
    );
    final disc = _num(
      json['discount_amount'] ?? json['discountAmount'] ?? json['discount'],
    );
    final parsedGrand = _num(
      json['grand_total'] ??
          json['grandTotal'] ??
          json['total_amount'] ??
          json['totalAmount'] ??
          json['net_amount'] ??
          json['netAmount'] ??
          json['final_amount'] ??
          json['amount'] ??
          json['total'],
    );
    final grand = parsedGrand > 0 ? parsedGrand : (sub + tax - disc);
    final rawStatus = _str(json['status'] ?? json['payment_status'], fallback: 'PAID');
    final normStatus = (rawStatus.toLowerCase() == 'completed' ||
            rawStatus.toLowerCase() == 'paid')
        ? 'PAID'
        : rawStatus.toUpperCase();

    return PosOrderModel(
      id: _str(json['id']),
      orderNumber: _str(
        json['order_number'] ??
            json['orderNumber'] ??
            json['invoice_number'] ??
            json['invoiceNumber'] ??
            json['bill_number'] ??
            json['bill_no'] ??
            json['number'],
        fallback: _str(json['id']),
      ),
      customerName: _str(
        json['customer_name'] ??
            json['customerName'] ??
            json['client_name'] ??
            custObj?['name'] ??
            custObj?['customer_name'],
        fallback: 'Walk-in Customer',
      ),
      subtotal: sub,
      taxTotal: tax,
      discountAmount: disc,
      grandTotal: grand,
      paymentMode: _str(
        json['payment_mode'] ??
            json['paymentMode'] ??
            json['payment_method'] ??
            json['mode'],
        fallback: 'Cash',
      ),
      status: normStatus,
      createdAt: DateTime.tryParse(
            _str(json['created_at'] ?? json['createdAt'] ?? json['date']),
          ) ??
          DateTime.now(),
      loyaltyPointsEarned: _int(
        json['loyalty_points_earned'] ?? json['loyaltyPointsEarned'],
      ),
      loyaltyPointsRedeemed: _int(
        json['loyalty_points_redeemed'] ?? json['loyaltyPointsRedeemed'],
      ),
      finalLoyaltyPoints: (json['updated_customer_loyalty_points'] ??
                  json['final_loyalty_points'] ??
                  json['remaining_loyalty_points']) !=
              null
          ? _int(
              json['updated_customer_loyalty_points'] ??
                  json['final_loyalty_points'] ??
                  json['remaining_loyalty_points'],
            )
          : null,
      items: items,
    );
  }
}

class PosTodaySummaryModel {
  final double totalSales;
  final int orderCount;
  final double cashSales;
  final double upiSales;

  const PosTodaySummaryModel({
    this.totalSales = 0,
    this.orderCount = 0,
    this.cashSales = 0,
    this.upiSales = 0,
  });

  factory PosTodaySummaryModel.fromJson(Map<String, dynamic> json) {
    return PosTodaySummaryModel(
      totalSales: _num(json['total_sales'] ?? json['totalSales']),
      orderCount: _int(json['order_count'] ?? json['orderCount']),
      cashSales: _num(json['cash_sales'] ?? json['cashSales']),
      upiSales: _num(json['upi_sales'] ?? json['upiSales']),
    );
  }
}

class PosProductAnalyticsModel {
  final int unitsSold;
  final double revenue;

  const PosProductAnalyticsModel({
    this.unitsSold = 0,
    this.revenue = 0,
  });

  factory PosProductAnalyticsModel.fromJson(Map<String, dynamic> json) {
    return PosProductAnalyticsModel(
      unitsSold: _int(json['units_sold'] ?? json['unitsSold']),
      revenue: _num(json['revenue']),
    );
  }
}

String _str(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  final s = value.toString().trim();
  if (s.isEmpty || s.toLowerCase() == 'null' || s.toLowerCase() == 'undefined') {
    return fallback;
  }
  return s;
}

double _num(dynamic value, {double fallback = 0}) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim()) ?? fallback;
}

int _int(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim()) ?? fallback;
}

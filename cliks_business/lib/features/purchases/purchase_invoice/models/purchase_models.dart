double _pToDouble(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  final parsed = double.tryParse(value.toString().replaceAll(',', '').trim());
  return parsed ?? fallback;
}

int _pToInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.round();
  final parsed = double.tryParse(value.toString().replaceAll(',', '').trim());
  return parsed?.round() ?? fallback;
}

String _pToStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  final s = value.toString().trim();
  return s.isEmpty ? fallback : s;
}

bool _pToBool(dynamic value, [bool fallback = false]) {
  if (value == null) return fallback;
  if (value is bool) return value;
  final s = value.toString().trim().toLowerCase();
  if (s == 'true' || s == '1' || s == 'yes') return true;
  if (s == 'false' || s == '0' || s == 'no') return false;
  return fallback;
}

/// Normalizes array responses from wrapped maps or raw lists.
List<Map<String, dynamic>> extractPurchaseJsonList(
  dynamic raw, [
  List<String> keys = const [
    'items',
    'purchases',
    'orders',
    'bills',
    'products',
    'stock',
    'suppliers',
    'warehouses',
    'returns',
    'messages',
    'chats',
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

class PurchaseLineItemModel {
  final String productId;
  final String name;
  final String sku;
  final int quantity;
  final int receivedQuantity;
  final double unitPrice;
  final double discountPercentage;
  final double taxPercentage;
  final double lineTotal;

  const PurchaseLineItemModel({
    this.productId = '',
    required this.name,
    this.sku = '',
    this.quantity = 1,
    this.receivedQuantity = 0,
    this.unitPrice = 0.0,
    this.discountPercentage = 0.0,
    this.taxPercentage = 18.0,
    this.lineTotal = 0.0,
  });

  int get remainingReceivable =>
      (quantity - receivedQuantity) > 0 ? (quantity - receivedQuantity) : 0;

  factory PurchaseLineItemModel.fromJson(Map<String, dynamic> json) {
    final qty = _pToInt(json['quantity'] ?? json['qty'], 1);
    final price = _pToDouble(
      json['unit_price'] ?? json['unitPrice'] ?? json['purchase_price'] ?? json['rate'] ?? json['price'],
    );
    final taxPct = _pToDouble(
      json['tax_percentage'] ?? json['gst_percentage'] ?? json['gstPercentage'] ?? json['taxRate'],
      18.0,
    );
    final discPct = _pToDouble(
      json['discount_percentage'] ?? json['discountPercentage'] ?? json['discount'],
    );
    final computedBase = (qty * price) * (1 - discPct / 100.0);
    final computedTotal = computedBase * (1 + taxPct / 100.0);
    return PurchaseLineItemModel(
      productId: _pToStr(json['product_id'] ?? json['productId'] ?? json['id']),
      name: _pToStr(json['name'] ?? json['product_name'] ?? json['item_name'], 'Item'),
      sku: _pToStr(json['sku']),
      quantity: qty,
      receivedQuantity: _pToInt(
        json['received_quantity'] ?? json['receivedQuantity'] ?? json['received_qty'],
      ),
      unitPrice: price,
      discountPercentage: discPct,
      taxPercentage: taxPct,
      lineTotal: _pToDouble(json['line_total'] ?? json['total'] ?? json['amount'], computedTotal),
    );
  }
}

class PurchaseOrderModel {
  final String id;
  final String purchaseNumber;
  final String purchaseDate;
  final DateTime? createdAt;
  final String dueDate;
  final String supplierId;
  final String supplierName;
  final String supplierGstin;
  final String supplierEmail;
  final String supplierPhone;
  final String warehouseId;
  final String warehouseName;
  final List<PurchaseLineItemModel> items;
  final double subtotal;
  final double discountTotal;
  final double gstTotal;
  final double cgst;
  final double sgst;
  final double igst;
  final double grandTotal;
  final double paidAmount;
  final String paymentMode;
  final String paymentStatus;
  final String status;
  final String orderType;
  final bool isIncoming;
  final bool supplierConfirmed;
  final String buyerName;
  final String buyerEmail;
  final double advanceAmount;
  final int orderedQty;
  final int receivedQty;
  final String notes;

  const PurchaseOrderModel({
    required this.id,
    required this.purchaseNumber,
    this.purchaseDate = '',
    this.createdAt,
    this.dueDate = '',
    this.supplierId = '',
    this.supplierName = '',
    this.supplierGstin = '',
    this.supplierEmail = '',
    this.supplierPhone = '',
    this.warehouseId = '',
    this.warehouseName = '',
    this.items = const [],
    this.subtotal = 0.0,
    this.discountTotal = 0.0,
    this.gstTotal = 0.0,
    this.cgst = 0.0,
    this.sgst = 0.0,
    this.igst = 0.0,
    this.grandTotal = 0.0,
    this.paidAmount = 0.0,
    this.paymentMode = '',
    this.paymentStatus = 'pending',
    this.status = 'Pending',
    this.orderType = 'PO',
    this.isIncoming = false,
    this.supplierConfirmed = false,
    this.buyerName = '',
    this.buyerEmail = '',
    this.advanceAmount = 0.0,
    this.orderedQty = 0,
    this.receivedQty = 0,
    this.notes = '',
  });

  double get outstandingAmount =>
      (grandTotal - paidAmount) > 0 ? (grandTotal - paidAmount) : 0.0;

  bool get isCancelled {
    final s = status.toUpperCase();
    return s.contains('CANCEL') || s.contains('REJECT') || s.contains('DELETED');
  }

  bool get isCompleted {
    final s = status.toUpperCase();
    final ps = paymentStatus.toUpperCase();
    return s == 'COMPLETED' || s == 'RECEIVED' || s == 'PAID' || ps == 'PAID';
  }

  bool get isBillRecord {
    final t = orderType.toUpperCase();
    final n = purchaseNumber.toUpperCase();
    final s = status.toUpperCase();
    return t.contains('BILL') ||
        t.contains('INVOICE') ||
        n.startsWith('BILL') ||
        n.startsWith('PI-') ||
        n.startsWith('EXP-') ||
        s == 'COMPLETED' ||
        s == 'RECEIVED' ||
        paidAmount > 0;
  }

  String get primaryItemSummary {
    if (items.isEmpty) return '—';
    if (items.length == 1) return items.first.name;
    return '${items.first.name} +${items.length - 1}';
  }

  int get totalOrderedQuantity {
    if (orderedQty > 0) return orderedQty;
    if (items.isEmpty) return 0;
    return items.fold<int>(0, (sum, i) => sum + i.quantity);
  }

  int get totalReceivedQuantity {
    if (receivedQty > 0) return receivedQty;
    return items.fold<int>(0, (sum, i) => sum + i.receivedQuantity);
  }

  int get remainingReceivableQuantity {
    final rem = totalOrderedQuantity - totalReceivedQuantity;
    return rem > 0 ? rem : 0;
  }

  factory PurchaseOrderModel.fromJson(
    Map<String, dynamic> json, {
    bool forceIncoming = false,
    String? currentAccountEmail,
  }) {
    final rawItems = json['items'] ?? json['line_items'] ?? json['products'];
    final parsedItems = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => PurchaseLineItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <PurchaseLineItemModel>[];

    final grandTotal = _pToDouble(
      json['grand_total'] ?? json['grandTotal'] ?? json['total_amount'] ?? json['totalPayable'] ?? json['total'],
    );
    final paidAmount = _pToDouble(
      json['paid_amount'] ?? json['paidAmount'] ?? json['advance_amount'] ?? json['advanceAmount'],
    );
    final cgst = _pToDouble(json['cgst'] ?? json['cgst_amount']);
    final sgst = _pToDouble(json['sgst'] ?? json['sgst_amount']);
    final igst = _pToDouble(json['igst'] ?? json['igst_amount']);
    var gstTotal = _pToDouble(
      json['gst_total'] ?? json['gstTotal'] ?? json['tax_amount'] ?? json['total_gst'],
    );
    if (gstTotal == 0 && (cgst > 0 || sgst > 0 || igst > 0)) {
      gstTotal = cgst + sgst + igst;
    }

    final statusStr = _pToStr(
      json['status'] ?? json['order_status'] ?? json['supplier_status'],
      'Pending',
    );
    final statusUpper = statusStr.toUpperCase();
    final typeStr = _pToStr(json['order_type'] ?? json['type'] ?? json['purchase_type'], 'PO');
    final direction = _pToStr(json['direction'] ?? json['flow'] ?? json['order_role'] ?? json['role']).toLowerCase();

    final supplierObj = json['supplier'] is Map
        ? Map<String, dynamic>.from(json['supplier'] as Map)
        : const <String, dynamic>{};
    final buyerObj = json['buyer'] is Map
        ? Map<String, dynamic>.from(json['buyer'] as Map)
        : const <String, dynamic>{};

    final buyerNameStr = _pToStr(
      json['buyer_name'] ?? json['buyerName'] ?? json['customer_name'] ?? buyerObj['name'],
    );
    final buyerEmailStr = _pToStr(
      json['buyer_email'] ?? json['buyerEmail'] ?? buyerObj['email'],
    );
    final supplierEmailStr = _pToStr(
      json['supplier_email'] ?? json['supplierEmail'] ?? supplierObj['email'],
    );
    final normalizedAccount = (currentAccountEmail ?? '').trim().toLowerCase();
    final isSupplierMatchingAccount = normalizedAccount.isNotEmpty &&
        supplierEmailStr.isNotEmpty &&
        supplierEmailStr.toLowerCase() == normalizedAccount;

    final isIncomingFlag = forceIncoming ||
        _pToBool(
          json['is_incoming'] ??
              json['isIncoming'] ??
              json['is_buyer_order'] ??
              json['isBuyerOrder'],
        ) ||
        direction == 'incoming' ||
        direction == 'inbound' ||
        direction == 'received' ||
        direction == 'supplier' ||
        typeStr.toUpperCase().contains('INCOMING') ||
        buyerNameStr.isNotEmpty ||
        buyerEmailStr.isNotEmpty ||
        isSupplierMatchingAccount ||
        statusUpper.contains('AWAITING YOUR REVIEW') ||
        statusUpper.contains('CONFIRMED BY YOU');

    return PurchaseOrderModel(
      id: _pToStr(json['id'] ?? json['_id'] ?? json['purchase_id']),
      purchaseNumber: _pToStr(
        json['purchase_number'] ?? json['purchaseNumber'] ?? json['po_number'] ?? json['bill_number'],
        'PO-${_pToStr(json['id'], '0')}',
      ),
      createdAt: DateTime.tryParse(_pToStr(json['created_at'] ?? json['createdAt'])),
      purchaseDate: _pToStr(
        json['purchase_date'] ?? json['purchaseDate'] ?? json['date'] ?? json['created_at'],
      ).split('T').first,
      dueDate: _pToStr(json['due_date'] ?? json['dueDate']).split('T').first,
      supplierId: _pToStr(json['supplier_id'] ?? json['supplierId'] ?? supplierObj['id']),
      supplierName: _pToStr(
        json['supplier_name'] ?? json['supplierName'] ?? supplierObj['name'],
        'Unknown Supplier',
      ),
      supplierGstin: _pToStr(
        json['supplier_gstin'] ?? json['supplierGstin'] ?? json['gstin'] ?? supplierObj['gstin'],
        'Unregistered',
      ),
      supplierEmail: _pToStr(
        json['supplier_email'] ?? json['supplierEmail'] ?? supplierObj['email'],
      ),
      supplierPhone: _pToStr(
        json['supplier_phone'] ?? json['supplierPhone'] ?? supplierObj['phone'],
      ),
      warehouseId: _pToStr(json['warehouse_id'] ?? json['warehouseId']),
      warehouseName: _pToStr(
        json['warehouse_name'] ?? json['warehouseName'] ?? json['warehouse_id'],
      ),
      items: parsedItems,
      subtotal: _pToDouble(json['subtotal'] ?? json['sub_total']),
      discountTotal: _pToDouble(json['discount_total'] ?? json['discountTotal']),
      gstTotal: gstTotal,
      cgst: cgst > 0 ? cgst : (igst == 0 && gstTotal > 0 ? gstTotal / 2 : 0.0),
      sgst: sgst > 0 ? sgst : (igst == 0 && gstTotal > 0 ? gstTotal / 2 : 0.0),
      igst: igst,
      grandTotal: grandTotal,
      paidAmount: paidAmount,
      paymentMode: _pToStr(json['payment_mode'] ?? json['paymentMode']),
      paymentStatus: _pToStr(json['payment_status'] ?? json['paymentStatus'], 'pending'),
      status: statusStr,
      orderType: typeStr,
      isIncoming: isIncomingFlag,
      supplierConfirmed: _pToBool(json['supplier_confirmed'] ?? json['supplierConfirmed']) ||
          statusStr.toUpperCase().contains('CONFIRM'),
      buyerName: buyerNameStr,
      buyerEmail: buyerEmailStr,
      advanceAmount: _pToDouble(json['advance_amount'] ?? json['advanceAmount'], paidAmount),
      orderedQty: _pToInt(json['ordered_qty'] ?? json['orderedQuantity'] ?? json['quantity']),
      receivedQty: _pToInt(json['received_qty'] ?? json['receivedQuantity']),
      notes: _pToStr(json['notes'] ?? json['remarks']),
    );
  }
}

class PurchaseProductModel {
  final String id;
  final String name;
  final String sku;
  final double purchasePrice;
  final double taxPercentage;
  final String unit;
  final String hsn;
  final bool isActive;

  const PurchaseProductModel({
    required this.id,
    required this.name,
    this.sku = '',
    this.purchasePrice = 0.0,
    this.taxPercentage = 18.0,
    this.unit = 'PCS',
    this.hsn = '',
    this.isActive = true,
  });

  factory PurchaseProductModel.fromJson(Map<String, dynamic> json) {
    return PurchaseProductModel(
      id: _pToStr(json['id'] ?? json['_id']),
      name: _pToStr(json['name'] ?? json['product_name'], 'Product'),
      sku: _pToStr(json['sku'] ?? json['item_code']),
      purchasePrice: _pToDouble(
        json['purchase_price'] ?? json['cost_price'] ?? json['unit_price'] ?? json['price'],
      ),
      taxPercentage: _pToDouble(
        json['tax_percentage'] ?? json['gst_percentage'] ?? json['gst'],
        18.0,
      ),
      unit: _pToStr(json['unit'], 'PCS'),
      hsn: _pToStr(json['hsn'] ?? json['hsn_code']),
      isActive: _pToBool(json['is_active'] ?? json['active'], true),
    );
  }
}

class PurchaseStockItemModel {
  final String id;
  final String productId;
  final String productName;
  final String warehouseId;
  final String warehouseName;
  final int quantity;
  final String unit;

  const PurchaseStockItemModel({
    required this.id,
    this.productId = '',
    required this.productName,
    this.warehouseId = '',
    this.warehouseName = '',
    this.quantity = 0,
    this.unit = 'PCS',
  });

  factory PurchaseStockItemModel.fromJson(Map<String, dynamic> json) {
    return PurchaseStockItemModel(
      id: _pToStr(json['id'] ?? json['_id']),
      productId: _pToStr(json['product_id'] ?? json['productId']),
      productName: _pToStr(json['product_name'] ?? json['name'], 'Item'),
      warehouseId: _pToStr(json['warehouse_id'] ?? json['warehouseId']),
      warehouseName: _pToStr(json['warehouse_name'] ?? json['warehouseName']),
      quantity: _pToInt(json['quantity'] ?? json['available_stock'] ?? json['stock']),
      unit: _pToStr(json['unit'], 'PCS'),
    );
  }
}

class PurchaseSupplierModel {
  final String id;
  final String name;
  final String gstin;
  final String email;
  final String phone;
  final String address;
  final bool isActive;
  final bool isNetwork;

  const PurchaseSupplierModel({
    required this.id,
    required this.name,
    this.gstin = '',
    this.email = '',
    this.phone = '',
    this.address = '',
    this.isActive = true,
    this.isNetwork = false,
  });

  factory PurchaseSupplierModel.fromJson(
    Map<String, dynamic> json, {
    bool isNetwork = false,
  }) {
    return PurchaseSupplierModel(
      id: _pToStr(json['id'] ?? json['_id']),
      name: _pToStr(json['name'] ?? json['supplier_name'] ?? json['business_name'], 'Supplier'),
      gstin: _pToStr(json['gstin'] ?? json['gst_number']),
      email: _pToStr(json['email']),
      phone: _pToStr(json['phone'] ?? json['mobile']),
      address: _pToStr(json['address'] ?? json['billing_address']),
      isActive: _pToBool(json['is_active'] ?? json['active'], true),
      isNetwork: isNetwork || _pToBool(json['is_network']),
    );
  }
}

class PurchaseWarehouseModel {
  final String id;
  final String name;
  final String branchId;
  final bool isActive;

  const PurchaseWarehouseModel({
    required this.id,
    required this.name,
    this.branchId = '',
    this.isActive = true,
  });

  factory PurchaseWarehouseModel.fromJson(Map<String, dynamic> json) {
    return PurchaseWarehouseModel(
      id: _pToStr(json['id'] ?? json['_id'] ?? json['warehouse_id']),
      name: _pToStr(json['name'] ?? json['warehouse_name'], 'Warehouse'),
      branchId: _pToStr(json['branch_id'] ?? json['branchId']),
      isActive: _pToBool(json['is_active'] ?? json['active'], true),
    );
  }
}

class PurchaseReturnModel {
  final String id;
  final String returnNumber;
  final String originalPurchaseNumber;
  final String supplierName;
  final String itemName;
  final int returnedQuantity;
  final double refundAmount;
  final String status;
  final String returnDate;

  const PurchaseReturnModel({
    required this.id,
    required this.returnNumber,
    this.originalPurchaseNumber = '',
    required this.supplierName,
    this.itemName = '—',
    this.returnedQuantity = 0,
    this.refundAmount = 0.0,
    this.status = '',
    this.returnDate = '',
  });

  factory PurchaseReturnModel.fromJson(Map<String, dynamic> json) {
    final supplierObj = json['supplier'] is Map
        ? Map<String, dynamic>.from(json['supplier'] as Map)
        : const <String, dynamic>{};
    final rawItems = json['items'] ?? json['line_items'] ?? json['products'];
    final parsedItems = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => PurchaseLineItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <PurchaseLineItemModel>[];

    final itemSummary = parsedItems.isNotEmpty
        ? parsedItems.map((i) => i.name).where((n) => n.isNotEmpty).join(', ')
        : _pToStr(
            json['item_name'] ?? json['product_name'] ?? json['items_summary'],
            '—',
          );
    final qtyFromItems = parsedItems.fold<int>(0, (s, i) => s + i.quantity);
    final returnedQty = _pToInt(
      json['returned_quantity'] ?? json['returned_qty'] ?? json['quantity'] ?? json['qty'],
      qtyFromItems,
    );

    return PurchaseReturnModel(
      id: _pToStr(json['id'] ?? json['_id'] ?? json['return_id']),
      returnNumber: _pToStr(
        json['return_number'] ??
            json['returnNumber'] ??
            json['ref_id'] ??
            json['refId'] ??
            json['credit_note_number'] ??
            json['creditNoteNumber'] ??
            json['cn_number'] ??
            json['reference_number'] ??
            json['bill_number'],
        'CN-${_pToStr(json['id'], '0')}',
      ),
      originalPurchaseNumber: _pToStr(
        json['purchase_number'] ?? json['original_purchase_number'] ?? json['bill_number'],
      ),
      supplierName: _pToStr(
        json['supplier_name'] ??
            json['supplierName'] ??
            json['vendor_name'] ??
            json['party_name'] ??
            supplierObj['name'],
        '—',
      ),
      itemName: itemSummary.isEmpty ? '—' : itemSummary,
      returnedQuantity: returnedQty,
      refundAmount: _pToDouble(
        json['refund_amount'] ??
            json['refundAmount'] ??
            json['credit_amount'] ??
            json['grand_total'] ??
            json['total_amount'] ??
            json['amount'],
      ),
      status: _pToStr(json['status'] ?? json['return_status'], 'COMPLETED'),
      returnDate: _pToStr(json['return_date'] ?? json['date'] ?? json['created_at']).split('T').first,
    );
  }
}

class PurchaseSettingsModel {
  final String defaultWarehouse;
  final String taxMode;
  final String purchasePrefix;
  final String defaultPaymentMode;

  const PurchaseSettingsModel({
    this.defaultWarehouse = '',
    this.taxMode = 'Exclusive (GST Extra)',
    this.purchasePrefix = 'PO',
    this.defaultPaymentMode = 'Credit',
  });

  factory PurchaseSettingsModel.fromJson(Map<String, dynamic> json) {
    return PurchaseSettingsModel(
      defaultWarehouse: _pToStr(json['default_warehouse'] ?? json['defaultWarehouse']),
      taxMode: _pToStr(json['tax_mode'] ?? json['taxMode'], 'Exclusive (GST Extra)'),
      purchasePrefix: _pToStr(json['purchase_prefix'] ?? json['purchasePrefix'], 'PO'),
      defaultPaymentMode: _pToStr(json['default_payment_mode'] ?? json['defaultPaymentMode'], 'Credit'),
    );
  }
}

class PurchaseChatMessageModel {
  final String id;
  final String senderId;
  final String senderName;
  final String message;
  final String createdAt;

  const PurchaseChatMessageModel({
    required this.id,
    this.senderId = '',
    this.senderName = '',
    required this.message,
    this.createdAt = '',
  });

  factory PurchaseChatMessageModel.fromJson(Map<String, dynamic> json) {
    return PurchaseChatMessageModel(
      id: _pToStr(json['id'] ?? json['_id']),
      senderId: _pToStr(json['sender_id'] ?? json['senderId']),
      senderName: _pToStr(json['sender_name'] ?? json['senderName']),
      message: _pToStr(json['message'] ?? json['content'] ?? json['text']),
      createdAt: _pToStr(json['created_at'] ?? json['createdAt']),
    );
  }
}

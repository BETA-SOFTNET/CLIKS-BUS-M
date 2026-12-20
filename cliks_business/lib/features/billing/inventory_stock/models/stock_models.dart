import 'package:flutter/foundation.dart';

int _toInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().replaceAll(',', '').trim()) ?? fallback;
}

double _toDouble(dynamic v, [double fallback = 0.0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().replaceAll(',', '').trim()) ?? fallback;
}

String _toStr(dynamic v, [String fallback = '']) {
  if (v == null) return fallback;
  return v.toString().trim();
}

DateTime? _toDate(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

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
    if (rest.isNotEmpty) groups.insert(0, rest);
    formattedInt = '${groups.join(',')},$lastThree';
  }
  return '${isNeg ? '-' : ''}₹$formattedInt$decPart';
}

String formatIndianInt(int number) {
  final isNeg = number < 0;
  final s = number.abs().toString();
  if (s.length <= 3) return '${isNeg ? '-' : ''}$s';
  final lastThree = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${isNeg ? '-' : ''}${groups.join(',')},$lastThree';
}

String formatDisplayDate(DateTime? dt, {String fallback = '—'}) {
  if (dt == null) return fallback;
  return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
}

@immutable
class StockRecordModel {
  final String id;
  final String productId;
  final String productName;
  final String sku;
  final String warehouseId;
  final String warehouseName;
  final int quantity;
  final int minStockLevel;
  final int? availableStock;
  final int? damagedQty;
  final int? expiredQty;
  final double? avgCost;
  final double? totalValuation;
  final String unit;
  final DateTime? updatedAt;
  final String hsnCode;
  final String barcode;
  final String categoryName;
  final String rackLocation;
  final String shelfLocation;
  final String binLocation;
  final double? sellingPrice;
  final String primaryVendor;

  const StockRecordModel({
    required this.id,
    required this.productId,
    required this.productName,
    this.sku = '',
    required this.warehouseId,
    required this.warehouseName,
    required this.quantity,
    this.minStockLevel = 0,
    this.availableStock,
    this.damagedQty,
    this.expiredQty,
    this.avgCost,
    this.totalValuation,
    this.unit = 'PCS',
    this.updatedAt,
    this.hsnCode = '',
    this.barcode = '',
    this.categoryName = '',
    this.rackLocation = '',
    this.shelfLocation = '',
    this.binLocation = '',
    this.sellingPrice,
    this.primaryVendor = '',
  });

  int get effectiveAvailableStock {
    if (availableStock != null) return availableStock!;
    final dmg = damagedQty ?? 0;
    final exp = expiredQty ?? 0;
    return (quantity - dmg - exp).clamp(0, quantity);
  }

  bool get isLowStock => minStockLevel > 0 && effectiveAvailableStock <= minStockLevel;

  double? effectiveUnitCost(double? fallbackProductCost) =>
      avgCost ?? fallbackProductCost;

  double? effectiveValuation(double? fallbackProductCost) {
    if (totalValuation != null) return totalValuation!;
    final cost = effectiveUnitCost(fallbackProductCost);
    if (cost == null) return null;
    return quantity * cost;
  }

  factory StockRecordModel.fromJson(Map<String, dynamic> json) {
    return StockRecordModel(
      id: _toStr(json['id'] ?? json['_id']),
      productId: _toStr(json['product_id']),
      productName: _toStr(json['product_name'] ?? json['name'], 'Unnamed Product'),
      sku: _toStr(json['sku']),
      warehouseId: _toStr(json['warehouse_id']),
      warehouseName: _toStr(
        json['warehouse_name'] ?? json['warehouse'] ?? json['location'],
        'Warehouse',
      ),
      quantity: _toInt(json['quantity'] ?? json['stock_quantity']),
      minStockLevel: _toInt(
        json['min_stock_level'] ?? json['min_stock'] ?? json['low_stock_threshold'],
      ),
      availableStock: json.containsKey('available_stock')
          ? _toInt(json['available_stock'])
          : null,
      damagedQty: json.containsKey('damaged_quantity') || json.containsKey('damaged_stock')
          ? _toInt(json['damaged_quantity'] ?? json['damaged_stock'])
          : null,
      expiredQty: json.containsKey('expired_quantity') || json.containsKey('expired_stock')
          ? _toInt(json['expired_quantity'] ?? json['expired_stock'])
          : null,
      avgCost: json.containsKey('average_cost') ||
              json.containsKey('avg_cost') ||
              json.containsKey('unit_price')
          ? _toDouble(
              json['average_cost'] ?? json['avg_cost'] ?? json['unit_price'],
            )
          : null,
      totalValuation: json.containsKey('total_valuation') ||
              json.containsKey('valuation') ||
              json.containsKey('value')
          ? _toDouble(
              json['total_valuation'] ?? json['valuation'] ?? json['value'],
            )
          : null,
      unit: _toStr(json['unit'], 'PCS'),
      updatedAt: _toDate(json['updated_at']),
      hsnCode: _toStr(json['hsn_code'] ?? json['hsn'] ?? json['sac_code']),
      barcode: _toStr(json['barcode'] ?? json['barcode_number']),
      categoryName: _toStr(json['category_name'] ?? json['category']),
      rackLocation: _toStr(json['rack_location'] ?? json['rack']),
      shelfLocation: _toStr(json['shelf_location'] ?? json['shelf']),
      binLocation: _toStr(json['bin_location'] ?? json['bin']),
      sellingPrice: json.containsKey('selling_price') || json.containsKey('retail_price')
          ? _toDouble(json['selling_price'] ?? json['retail_price'])
          : null,
      primaryVendor: _toStr(json['primary_vendor'] ?? json['vendor_name'] ?? json['supplier_name']),
    );
  }
}

@immutable
class StockMovementModel {
  final String id;
  final String productId;
  final String productName;
  final String warehouseId;
  final String warehouseName;
  final String fromWarehouseName;
  final String toWarehouseName;
  final String type;
  final int quantity;
  final String reason;
  final String status;
  final DateTime? createdAt;
  final String referenceNumber;
  final String whenPurchasedLabel;
  final String handledBy;
  final String counterparty;
  final double? unitRate;
  final int? balanceAfter;

  const StockMovementModel({
    required this.id,
    required this.productId,
    this.productName = '',
    this.warehouseId = '',
    this.warehouseName = '',
    this.fromWarehouseName = '',
    this.toWarehouseName = '',
    required this.type,
    required this.quantity,
    this.reason = '',
    this.status = 'COMPLETED',
    this.createdAt,
    this.referenceNumber = '',
    this.whenPurchasedLabel = '',
    this.handledBy = '',
    this.counterparty = '',
    this.unitRate,
    this.balanceAfter,
  });

  bool get isTransfer => type.toLowerCase().contains('transfer');

  bool get isInward {
    final t = type.toLowerCase();
    return t.contains('purchase') ||
        t.contains('inward') ||
        t.contains('receive') ||
        t.contains('increase') ||
        t.contains('opening') ||
        t.contains('found') ||
        t == 'in' ||
        t == 'add';
  }

  bool get isOutward {
    final t = type.toLowerCase();
    return t.contains('sale') ||
        t.contains('outward') ||
        t.contains('dispatch') ||
        t.contains('decrease') ||
        t.contains('shrink') ||
        t.contains('reduce') ||
        t == 'out';
  }

  bool get isAdjustment {
    final t = type.toLowerCase();
    return t.contains('adjust') ||
        t.contains('audit') ||
        t.contains('shrink') ||
        t.contains('found');
  }

  int get qtyIn => isInward ? quantity.abs() : 0;

  int get qtyOut => isOutward ? quantity.abs() : 0;

  bool get isInTransit {
    final s = status.toLowerCase();
    return s.contains('transit') || s == 'pending' || s == 'dispatched';
  }

  factory StockMovementModel.fromJson(Map<String, dynamic> json) {
    return StockMovementModel(
      id: _toStr(json['id'] ?? json['_id']),
      productId: _toStr(json['product_id']),
      productName: _toStr(json['product_name']),
      warehouseId: _toStr(json['warehouse_id']),
      warehouseName: _toStr(json['warehouse_name'] ?? json['warehouse']),
      fromWarehouseName: _toStr(json['from_warehouse_name'] ?? json['from_warehouse']),
      toWarehouseName: _toStr(json['to_warehouse_name'] ?? json['to_warehouse']),
      type: _toStr(json['type'] ?? json['adjustment_type'] ?? json['movement_type'], 'adjustment'),
      quantity: _toInt(json['quantity'] ?? json['qty']),
      reason: _toStr(json['reason'] ?? json['notes']),
      status: _toStr(json['status'], 'COMPLETED'),
      createdAt: _toDate(json['created_at'] ?? json['date']),
      referenceNumber: _toStr(
        json['reference_number'] ??
            json['po_number'] ??
            json['bill_number'] ??
            json['invoice_number'] ??
            json['ref_no'],
      ),
      whenPurchasedLabel: _toStr(json['when_purchased'] ?? json['purchase_date']),
      handledBy: _toStr(
        json['handled_by'] ??
            json['received_by'] ??
            json['audited_by'] ??
            json['staff_name'] ??
            json['user_name'],
      ),
      counterparty: _toStr(
        json['counterparty'] ??
            json['vendor_name'] ??
            json['supplier_name'] ??
            json['customer_name'],
      ),
      unitRate: json.containsKey('unit_rate') || json.containsKey('rate') || json.containsKey('cost_price')
          ? _toDouble(json['unit_rate'] ?? json['rate'] ?? json['cost_price'])
          : null,
      balanceAfter: json.containsKey('balance_after') || json.containsKey('new_quantity') || json.containsKey('running_balance')
          ? _toInt(json['balance_after'] ?? json['new_quantity'] ?? json['running_balance'])
          : null,
    );
  }
}

@immutable
class StockWarehouseOption {
  final String id;
  final String name;
  final bool isActive;

  const StockWarehouseOption({
    required this.id,
    required this.name,
    this.isActive = true,
  });

  factory StockWarehouseOption.fromJson(Map<String, dynamic> json) {
    final activeRaw = json['is_active'];
    final active = activeRaw == null
        ? true
        : (activeRaw is bool ? activeRaw : activeRaw.toString() != '0');
    return StockWarehouseOption(
      id: _toStr(json['id'] ?? json['warehouse_id']),
      name: _toStr(json['name'] ?? json['warehouse_name'], 'Warehouse'),
      isActive: active,
    );
  }
}

@immutable
class StockProductMeta {
  final String id;
  final String name;
  final String sku;
  final String unit;
  final double purchasePrice;
  final double sellingPrice;
  final bool isUnlimited;
  final String hsnCode;
  final String barcode;
  final String categoryName;
  final String rackLocation;
  final String shelfLocation;
  final String binLocation;
  final String primaryVendor;
  final int damagedStock;
  final int expiredStock;
  final int minStockLevel;
  final String warehouseId;
  final String warehouseName;
  final String batchNumber;
  final DateTime? expiryDate;
  final int quantity;

  const StockProductMeta({
    required this.id,
    required this.name,
    this.sku = '',
    this.unit = 'PCS',
    this.purchasePrice = 0.0,
    this.sellingPrice = 0.0,
    this.isUnlimited = false,
    this.hsnCode = '',
    this.barcode = '',
    this.categoryName = '',
    this.rackLocation = '',
    this.shelfLocation = '',
    this.binLocation = '',
    this.primaryVendor = '',
    this.damagedStock = 0,
    this.expiredStock = 0,
    this.minStockLevel = 0,
    this.warehouseId = '',
    this.warehouseName = '',
    this.batchNumber = '',
    this.expiryDate,
    this.quantity = 0,
  });

  factory StockProductMeta.fromJson(Map<String, dynamic> json) {
    final whIdRaw = _toStr(json['warehouse_id'] ?? json['godown_id']);
    final whNumeric = int.tryParse(whIdRaw);
    final whNameFallback = _toStr(
      json['warehouse_name'] ??
          json['godown_name'] ??
          (json['warehouse'] is Map
              ? (json['warehouse'] as Map)['name']
              : json['warehouse']),
    );
    final resolvedWhName =
        (whNumeric == null && whIdRaw.isNotEmpty) ? whIdRaw : whNameFallback;

    return StockProductMeta(
      id: _toStr(json['id'] ?? json['_id']),
      name: _toStr(json['name'] ?? json['product_name']),
      sku: _toStr(json['sku']),
      unit: _toStr(json['unit'], 'PCS'),
      purchasePrice: _toDouble(json['purchase_price']),
      sellingPrice: _toDouble(json['selling_price']),
      isUnlimited: json['is_unlimited'] == true || json['is_unlimited'] == 1,
      hsnCode: _toStr(json['hsn_code'] ?? json['hsn'] ?? json['sac_code']),
      barcode: _toStr(json['barcode'] ?? json['barcode_number']),
      categoryName: _toStr(json['category_name'] ?? json['category']),
      rackLocation: _toStr(json['rack_location'] ?? json['rack_number'] ?? json['rack']),
      shelfLocation: _toStr(json['shelf_location'] ?? json['shelf_number'] ?? json['shelf']),
      binLocation: _toStr(json['bin_location'] ?? json['bin_number'] ?? json['bin']),
      primaryVendor: _toStr(json['primary_vendor'] ?? json['vendor_name'] ?? json['supplier_name']),
      damagedStock: _toInt(json['damaged_stock'] ?? json['damaged_quantity']),
      expiredStock: _toInt(json['expired_stock'] ?? json['expired_quantity']),
      minStockLevel: _toInt(json['min_stock_level'] ?? json['min_stock']),
      warehouseId: whIdRaw,
      warehouseName: resolvedWhName,
      batchNumber: _toStr(json['batch_number'] ?? json['batch_no']),
      expiryDate: _toDate(json['expiry_date']),
      quantity: _toInt(json['quantity'] ?? json['stock_quantity']),
    );
  }
}

@immutable
class StockBatchModel {
  final String id;
  final String batchNumber;
  final String productId;
  final String productName;
  final DateTime? mfgDate;
  final DateTime? expiryDate;
  final int quantity;
  final String warehouseName;

  const StockBatchModel({
    required this.id,
    required this.batchNumber,
    required this.productId,
    required this.productName,
    this.mfgDate,
    this.expiryDate,
    required this.quantity,
    this.warehouseName = '',
  });

  int? daysToExpiry([DateTime? now]) {
    if (expiryDate == null) return null;
    final ref = now ?? DateTime.now();
    return expiryDate!.difference(DateTime(ref.year, ref.month, ref.day)).inDays;
  }

  bool isExpired([DateTime? now]) {
    final d = daysToExpiry(now);
    return d != null && d < 0;
  }

  bool isExpiringSoon([DateTime? now]) {
    final d = daysToExpiry(now);
    return d != null && d >= 0 && d <= 120;
  }

  factory StockBatchModel.fromJson(Map<String, dynamic> json) {
    return StockBatchModel(
      id: _toStr(json['id'] ?? json['_id']),
      batchNumber: _toStr(json['batch_number'] ?? json['batch_no'], 'BATCH'),
      productId: _toStr(json['product_id']),
      productName: _toStr(json['product_name']),
      mfgDate: _toDate(json['mfg_date'] ?? json['manufacturing_date']),
      expiryDate: _toDate(json['expiry_date']),
      quantity: _toInt(json['quantity'] ?? json['batch_qty']),
      warehouseName: _toStr(json['warehouse_name']),
    );
  }
}

@immutable
class ProductCustomerSaleModel {
  final String customerId;
  final String customerName;
  final int quantity;
  final double amount;
  final DateTime? lastOrderDate;

  const ProductCustomerSaleModel({
    required this.customerId,
    required this.customerName,
    required this.quantity,
    required this.amount,
    this.lastOrderDate,
  });
}

@immutable
class ProductDailySalesModel {
  final String productId;
  final String productName;
  final String sku;
  final double sellingPrice;
  final int startingQuantity;
  final int currentStock;
  final String unit;
  final int dailyQty;
  final double dailyAmount;
  final int intervalQty;
  final double intervalAmount;
  final List<ProductCustomerSaleModel> customers;

  const ProductDailySalesModel({
    required this.productId,
    required this.productName,
    this.sku = '',
    this.sellingPrice = 0.0,
    this.startingQuantity = 0,
    required this.currentStock,
    this.unit = 'PCS',
    this.dailyQty = 0,
    this.dailyAmount = 0.0,
    this.intervalQty = 0,
    this.intervalAmount = 0.0,
    this.customers = const [],
  });
}

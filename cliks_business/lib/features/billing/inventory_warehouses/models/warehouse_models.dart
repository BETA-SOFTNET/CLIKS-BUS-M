import 'package:flutter/foundation.dart';

int _toInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().replaceAll(',', '').trim()) ?? fallback;
}

int? _toNullableInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().replaceAll(',', '').trim());
}

double _toDouble(dynamic v, [double fallback = 0.0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().replaceAll(',', '').trim()) ?? fallback;
}

double? _toNullableDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().replaceAll(',', '').trim());
}

String _toStr(dynamic v, [String fallback = '']) {
  if (v == null) return fallback;
  return v.toString().trim();
}

bool _toBool(dynamic v, [bool fallback = false]) {
  if (v == null) return fallback;
  if (v is bool) return v;
  final s = v.toString().trim().toLowerCase();
  return s == 'true' || s == '1' || s == 'yes';
}

DateTime? _toDate(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

String formatWarehouseInr(double amount, {int decimals = 0}) {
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

String formatWarehouseInt(int number) {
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

String formatWarehouseDate(DateTime? dt, {String fallback = '—'}) {
  if (dt == null) return fallback;
  return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}

@immutable
class WarehouseFacilityModel {
  final String id;
  final String name;
  final String code;
  final String location;
  final int capacity;
  final bool isDefault;
  final bool isActive;
  final String branchId;
  final String facilityType;
  final String address;
  final String city;
  final String state;
  final String pincode;
  final String contactPerson;
  final String phone;
  final String email;
  final double? backendUtilizationPct;
  final int? occupiedCapacity;

  const WarehouseFacilityModel({
    required this.id,
    required this.name,
    required this.code,
    this.location = '',
    this.capacity = 0,
    this.isDefault = false,
    this.isActive = true,
    this.branchId = '',
    this.facilityType = '',
    this.address = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.contactPerson = '',
    this.phone = '',
    this.email = '',
    this.backendUtilizationPct,
    this.occupiedCapacity,
  });

  String get displayAddress {
    if (address.isNotEmpty) {
      final parts = [
        address,
        if (city.isNotEmpty) city,
        if (state.isNotEmpty || pincode.isNotEmpty)
          [if (state.isNotEmpty) state, if (pincode.isNotEmpty) pincode]
              .join(' - '),
      ];
      return parts.join(', ');
    }
    if (location.isNotEmpty) return location;
    final geo = [city, state, pincode].where((e) => e.isNotEmpty).toList();
    return geo.isNotEmpty ? geo.join(', ') : '—';
  }

  /// Computes utilization percentage when reliable (`backendUtilizationPct` or
  /// `occupiedUnits / capacity * 100` when capacity > 0 and units match).
  double? effectiveUtilizationPct(int occupiedUnits) {
    if (backendUtilizationPct != null) {
      return backendUtilizationPct!.clamp(0.0, 100.0);
    }
    if (capacity > 0) {
      final used = occupiedCapacity ?? occupiedUnits;
      return ((used / capacity) * 100).clamp(0.0, 100.0);
    }
    return null;
  }

  factory WarehouseFacilityModel.fromJson(Map<String, dynamic> json) {
    final loc = _toStr(json['location']);
    final addr = _toStr(json['address']);
    return WarehouseFacilityModel(
      id: _toStr(json['id'] ?? json['_id'] ?? json['warehouse_id']),
      name: _toStr(json['name'] ?? json['warehouse_name'], 'Warehouse'),
      code: _toStr(json['code'] ?? json['warehouse_code']),
      location: loc,
      capacity: _toInt(json['capacity'] ?? json['max_capacity']),
      isDefault: _toBool(json['is_default']),
      isActive: _toBool(json['is_active'], true),
      branchId: _toStr(json['branch_id']),
      facilityType: _toStr(json['facility_type'] ?? json['type']),
      address: addr.isNotEmpty ? addr : loc,
      city: _toStr(json['city']),
      state: _toStr(json['state']),
      pincode: _toStr(json['pincode'] ?? json['postal_code']),
      contactPerson: _toStr(
        json['contact_person'] ??
            json['manager_name'] ??
            json['contact_name'],
      ),
      phone: _toStr(
        json['phone'] ?? json['mobile'] ?? json['contact_phone'],
      ),
      email: _toStr(json['email'] ?? json['contact_email']),
      backendUtilizationPct: _toNullableDouble(
        json['capacity_utilization'] ??
            json['utilization_percentage'] ??
            json['utilization'],
      ),
      occupiedCapacity: _toNullableInt(
        json['occupied_capacity'] ?? json['used_capacity'],
      ),
    );
  }
}

@immutable
class WarehouseStockRowModel {
  final String id;
  final String productId;
  final String productName;
  final String sku;
  final String warehouseId;
  final String warehouseName;
  final String storageZone;
  final String categoryName;
  final int quantity;
  final int minStockLevel;
  final int? damagedQty;
  final int? inTransitQty;
  final double? avgCost;
  final double? totalValuation;
  final String unit;
  final DateTime? updatedAt;

  const WarehouseStockRowModel({
    required this.id,
    required this.productId,
    required this.productName,
    this.sku = '',
    required this.warehouseId,
    required this.warehouseName,
    this.storageZone = '',
    this.categoryName = '',
    required this.quantity,
    this.minStockLevel = 0,
    this.damagedQty,
    this.inTransitQty,
    this.avgCost,
    this.totalValuation,
    this.unit = 'PCS',
    this.updatedAt,
  });

  String stockStatusLabel([int? overrideMinStock]) {
    if (quantity <= 0) return 'Out of Stock';
    final min = overrideMinStock ?? minStockLevel;
    if (min > 0 && quantity <= min) return 'Low Stock';
    return 'In Stock';
  }

  double? effectiveValuation(double? fallbackPurchaseCost) {
    if (totalValuation != null) return totalValuation!;
    final cost = avgCost ?? fallbackPurchaseCost;
    if (cost == null) return null;
    return quantity * cost;
  }

  factory WarehouseStockRowModel.fromJson(Map<String, dynamic> json) {
    final rackParts = [
      _toStr(json['storage_zone'] ?? json['zone']),
      _toStr(json['rack_location'] ?? json['rack']),
      _toStr(json['shelf_location'] ?? json['shelf']),
      _toStr(json['bin_location'] ?? json['bin']),
    ].where((s) => s.isNotEmpty).toList();

    return WarehouseStockRowModel(
      id: _toStr(json['id'] ?? json['_id']),
      productId: _toStr(json['product_id']),
      productName: _toStr(
        json['product_name'] ?? json['name'],
        'Unnamed Product',
      ),
      sku: _toStr(json['sku']),
      warehouseId: _toStr(json['warehouse_id']),
      warehouseName: _toStr(
        json['warehouse_name'] ?? json['warehouse'],
        'Warehouse',
      ),
      storageZone: rackParts.join(' • '),
      categoryName: _toStr(json['category_name'] ?? json['category']),
      quantity: _toInt(json['quantity'] ?? json['stock_quantity'] ?? json['stock']),
      minStockLevel: _toInt(json['min_stock_level']),
      damagedQty: json.containsKey('damaged_quantity') ||
              json.containsKey('damaged_stock') ||
              json.containsKey('damaged_qty')
          ? _toInt(
              json['damaged_quantity'] ??
                  json['damaged_stock'] ??
                  json['damaged_qty'],
            )
          : null,
      inTransitQty: json.containsKey('in_transit') ||
              json.containsKey('in_transit_qty')
          ? _toInt(json['in_transit_qty'] ?? json['in_transit'])
          : null,
      avgCost: _toNullableDouble(
        json['average_cost'] ?? json['avg_cost'] ?? json['purchase_price'],
      ),
      totalValuation: _toNullableDouble(
        json['total_valuation'] ?? json['valuation'],
      ),
      unit: _toStr(json['unit'], 'PCS'),
      updatedAt: _toDate(json['updated_at']),
    );
  }
}

@immutable
class WarehouseTransferModel {
  final String id;
  final String productId;
  final String productName;
  final String fromWarehouseId;
  final String fromWarehouseName;
  final String toWarehouseId;
  final String toWarehouseName;
  final int quantity;
  final String status;
  final String notes;
  final DateTime? createdAt;

  const WarehouseTransferModel({
    required this.id,
    required this.productId,
    this.productName = '',
    this.fromWarehouseId = '',
    this.fromWarehouseName = '',
    this.toWarehouseId = '',
    this.toWarehouseName = '',
    required this.quantity,
    this.status = '',
    this.notes = '',
    this.createdAt,
  });

  bool get isInTransit {
    final s = status.trim().toLowerCase();
    return s == 'in_transit' ||
        s == 'in transit' ||
        s == 'pending' ||
        s == 'dispatched';
  }

  factory WarehouseTransferModel.fromJson(Map<String, dynamic> json) {
    return WarehouseTransferModel(
      id: _toStr(json['id'] ?? json['_id']),
      productId: _toStr(json['product_id']),
      productName: _toStr(json['product_name']),
      fromWarehouseId: _toStr(json['from_warehouse_id']),
      fromWarehouseName: _toStr(
        json['from_warehouse_name'] ?? json['from_warehouse'],
      ),
      toWarehouseId: _toStr(json['to_warehouse_id']),
      toWarehouseName: _toStr(
        json['to_warehouse_name'] ?? json['to_warehouse'],
      ),
      quantity: _toInt(json['quantity'] ?? json['qty']),
      status: _toStr(json['status']),
      notes: _toStr(json['notes'] ?? json['reason']),
      createdAt: _toDate(json['created_at']),
    );
  }
}

@immutable
class GoodsInwardReceiptModel {
  final String id;
  final String inwardCode;
  final String purchaseId;
  final String purchaseBillRef;
  final String productId;
  final String productDescription;
  final int receivedQty;
  final String unit;
  final String receivedBy;
  final DateTime? dateReceived;
  final String destinationWarehouseId;
  final String destinationWarehouseName;
  final String notes;

  const GoodsInwardReceiptModel({
    required this.id,
    required this.inwardCode,
    this.purchaseId = '',
    this.purchaseBillRef = '',
    this.productId = '',
    required this.productDescription,
    required this.receivedQty,
    this.unit = 'PCS',
    this.receivedBy = '',
    this.dateReceived,
    this.destinationWarehouseId = '',
    this.destinationWarehouseName = '',
    this.notes = '',
  });

  factory GoodsInwardReceiptModel.fromJson(Map<String, dynamic> json) {
    final rawId = _toStr(json['id'] ?? json['_id']);
    final code = _toStr(
      json['inward_id'] ??
          json['receipt_number'] ??
          json['inward_code'] ??
          json['reference_number'],
    );
    return GoodsInwardReceiptModel(
      id: rawId,
      inwardCode: code.isNotEmpty
          ? code
          : (rawId.isNotEmpty ? 'INW-$rawId' : 'INW'),
      purchaseId: _toStr(json['purchase_id']),
      purchaseBillRef: _toStr(
        json['purchase_bill_ref'] ??
            json['purchase_number'] ??
            json['po_number'] ??
            json['bill_number'] ??
            json['reference_number'],
        '—',
      ),
      productId: _toStr(json['product_id']),
      productDescription: _toStr(
        json['product_description'] ?? json['product_name'],
        'Unnamed Product',
      ),
      receivedQty: _toInt(json['received_qty'] ?? json['quantity']),
      unit: _toStr(json['unit'], 'PCS'),
      receivedBy: _toStr(
        json['received_by'] ??
            json['handled_by'] ??
            json['staff_name'] ??
            json['user_name'],
        '—',
      ),
      dateReceived: _toDate(json['date_received'] ?? json['created_at']),
      destinationWarehouseId: _toStr(
        json['destination_warehouse_id'] ?? json['warehouse_id'],
      ),
      destinationWarehouseName: _toStr(
        json['destination_warehouse_name'] ??
            json['destination_warehouse'] ??
            json['warehouse_name'],
        '—',
      ),
      notes: _toStr(json['notes'] ?? json['reason']),
    );
  }
}

@immutable
class WarehouseProductLookupModel {
  final String id;
  final String name;
  final String sku;
  final String unit;
  final double purchasePrice;
  final String storageZone;
  final String categoryName;
  final String warehouseId;
  final String warehouseName;
  final int stockQuantity;
  final int minStockLevel;

  const WarehouseProductLookupModel({
    required this.id,
    required this.name,
    this.sku = '',
    this.unit = 'PCS',
    this.purchasePrice = 0.0,
    this.storageZone = '',
    this.categoryName = '',
    this.warehouseId = '',
    this.warehouseName = '',
    this.stockQuantity = 0,
    this.minStockLevel = 0,
  });

  factory WarehouseProductLookupModel.fromJson(Map<String, dynamic> json) {
    final rackParts = [
      _toStr(json['storage_zone'] ?? json['zone']),
      _toStr(json['rack_location'] ?? json['rack']),
      _toStr(json['shelf_location'] ?? json['shelf']),
      _toStr(json['bin_location'] ?? json['bin']),
    ].where((s) => s.isNotEmpty).toList();
    return WarehouseProductLookupModel(
      id: _toStr(json['id'] ?? json['_id']),
      name: _toStr(json['name'] ?? json['product_name'], 'Unnamed Product'),
      sku: _toStr(json['sku']),
      unit: _toStr(json['unit'], 'PCS'),
      purchasePrice: _toDouble(json['purchase_price']),
      storageZone: rackParts.join(' • '),
      categoryName: _toStr(json['category_name'] ?? json['category']),
      warehouseId: _toStr(json['warehouse_id']),
      warehouseName: _toStr(json['warehouse_name'] ?? json['warehouse']),
      stockQuantity: _toInt(json['stock_quantity'] ?? json['quantity'] ?? json['opening_stock']),
      minStockLevel: _toInt(json['min_stock_level']),
    );
  }
}

@immutable
class PurchaseOrderLineLookup {
  final String productId;
  final String productName;
  final String sku;
  final int orderedQty;
  final int receivedQty;
  final String unit;

  const PurchaseOrderLineLookup({
    required this.productId,
    required this.productName,
    this.sku = '',
    required this.orderedQty,
    this.receivedQty = 0,
    this.unit = 'PCS',
  });

  int get remainingQty => (orderedQty - receivedQty).clamp(0, orderedQty);

  factory PurchaseOrderLineLookup.fromJson(Map<String, dynamic> json) {
    return PurchaseOrderLineLookup(
      productId: _toStr(json['product_id']),
      productName: _toStr(
        json['product_name'] ?? json['name'] ?? json['item_name'],
        'Product',
      ),
      sku: _toStr(json['sku']),
      orderedQty: _toInt(json['quantity'] ?? json['ordered_quantity']),
      receivedQty: _toInt(json['received_quantity'] ?? json['received_qty']),
      unit: _toStr(json['unit'], 'PCS'),
    );
  }
}

@immutable
class PurchaseOrderLookupModel {
  final String id;
  final String purchaseNumber;
  final String supplierName;
  final String status;
  final List<PurchaseOrderLineLookup> items;

  const PurchaseOrderLookupModel({
    required this.id,
    required this.purchaseNumber,
    this.supplierName = '',
    this.status = '',
    this.items = const [],
  });

  factory PurchaseOrderLookupModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['line_items'];
    final parsedItems = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map(
              (e) => PurchaseOrderLineLookup.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList()
        : const <PurchaseOrderLineLookup>[];
    final rawId = _toStr(json['id'] ?? json['_id']);
    return PurchaseOrderLookupModel(
      id: rawId,
      purchaseNumber: _toStr(
        json['purchase_number'] ?? json['po_number'] ?? json['bill_number'],
        rawId.isNotEmpty ? 'PO-$rawId' : 'PO',
      ),
      supplierName: _toStr(json['supplier_name'] ?? json['vendor_name']),
      status: _toStr(json['status']),
      items: parsedItems,
    );
  }
}

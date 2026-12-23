import 'package:flutter/foundation.dart';

double _toDouble(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().replaceAll(',', '').trim()) ??
      fallback;
}

int _toInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().replaceAll(',', '').trim()) ?? fallback;
}

bool _toBool(dynamic value, [bool fallback = false]) {
  if (value == null) return fallback;
  if (value is bool) return value;
  final s = value.toString().trim().toLowerCase();
  if (s == 'true' || s == '1' || s == 'yes') return true;
  if (s == 'false' || s == '0' || s == 'no') return false;
  return fallback;
}

String _toStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString().trim();
}

/// Formats numbers in Indian numbering system (`₹1,45,000`).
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

String formatIndianQuantity(double number) {
  final intPart = number.truncate();
  final formattedInt = formatIndianInt(intPart);
  final fixed = number.toStringAsFixed(2);
  final dotIdx = fixed.indexOf('.');
  if (dotIdx == -1) return formattedInt;
  final dec = fixed.substring(dotIdx).replaceAll(RegExp(r'0+$'), '');
  if (dec == '.' || dec.isEmpty) return formattedInt;
  return '$formattedInt$dec';
}

@immutable
class ProductModel {
  final String id;
  final String name;
  final String shortName;
  final String sku;
  final String code;
  final String barcode;
  final String hsnCode;
  final String category;
  final int? categoryId;
  final String subcategory;
  final String brand;
  final String unit;
  final String productType; // physical / service
  final double purchasePrice;
  final double sellingPrice;
  final double wholesalePrice;
  final double dealerPrice;
  final double mrp;
  final double discountPercent;
  final int gstRate;
  final String taxType;
  final int stockQuantity;
  final int minStockLevel;
  final int reorderLevel;
  final int damagedQuantity;
  final int expiredQuantity;
  final bool isUnlimited;
  final int? warehouseId;
  final String warehouseName;
  final String imageUrl;

  const ProductModel({
    required this.id,
    required this.name,
    this.shortName = '',
    this.sku = '',
    this.code = '',
    this.barcode = '',
    this.hsnCode = '',
    this.category = '',
    this.categoryId,
    this.subcategory = '',
    this.brand = '',
    this.unit = 'PCS',
    this.productType = 'physical',
    this.purchasePrice = 0.0,
    this.sellingPrice = 0.0,
    this.wholesalePrice = 0.0,
    this.dealerPrice = 0.0,
    this.mrp = 0.0,
    this.discountPercent = 0.0,
    this.gstRate = 0,
    this.taxType = 'Tax Inclusive',
    this.stockQuantity = 0,
    this.minStockLevel = 0,
    this.reorderLevel = 0,
    this.damagedQuantity = 0,
    this.expiredQuantity = 0,
    this.isUnlimited = false,
    this.warehouseId,
    this.warehouseName = '',
    this.imageUrl = '',
  });

  bool get isService => productType.trim().toLowerCase() == 'service';

  String get stockStatus {
    if (isUnlimited || isService) return 'UNLIMITED';
    if (stockQuantity <= 0) return 'OUT OF STOCK';
    if (minStockLevel > 0 && stockQuantity <= minStockLevel) return 'LOW STOCK';
    return 'IN STOCK';
  }

  int get sellableQuantity => isUnlimited
      ? stockQuantity
      : (stockQuantity - damagedQuantity - expiredQuantity).clamp(
          0,
          stockQuantity,
        );

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final id = _toStr(json['id'] ?? json['_id']);
    final code = _toStr(json['product_code'] ?? json['code']);
    final catIdRaw = json['category_id'];
    final whIdRaw =
        json['warehouse_id'] ??
        json['godown_id'] ??
        (json['warehouse'] is Map ? (json['warehouse'] as Map)['id'] : null);
    final parsedWhId = whIdRaw != null
        ? int.tryParse(whIdRaw.toString().replaceAll(',', '').trim())
        : null;
    final whIdText = parsedWhId == null ? _toStr(whIdRaw) : '';
    final whNameRaw =
        json['warehouse_name'] ??
        json['godown_name'] ??
        (json['warehouse'] is Map
            ? (json['warehouse'] as Map)['name']
            : json['warehouse']) ??
        json['godown'];
    final whNameFallback = _toStr(whNameRaw);
    final resolvedWhName = whIdText.isNotEmpty ? whIdText : whNameFallback;

    return ProductModel(
      id: id,
      name: _toStr(json['name'] ?? json['product_name'], 'Unnamed Product'),
      shortName: _toStr(json['short_name'] ?? json['short_display_name']),
      sku: _toStr(json['sku']),
      code: code.isNotEmpty ? code : (id.isNotEmpty ? 'PRO-$id' : ''),
      barcode: _toStr(json['barcode']),
      hsnCode: _toStr(json['hsn_code'] ?? json['hsn']),
      category: _toStr(
        json['category'] ?? json['category_name'],
        'Uncategorized',
      ),
      categoryId: catIdRaw != null ? _toInt(catIdRaw) : null,
      subcategory: _toStr(json['subcategory'] ?? json['subcategory_name']),
      brand: _toStr(json['brand']),
      unit: _toStr(json['unit'], 'PCS'),
      productType: () {
        final raw = _toStr(
          json['product_type'] ??
              json['type'] ??
              (json['is_service'] == true ? 'service' : 'physical'),
          'physical',
        ).toLowerCase();
        if (raw == 'product') return 'physical';
        return raw;
      }(),
      purchasePrice: _toDouble(json['purchase_price'] ?? json['buy_price']),
      sellingPrice: _toDouble(
        json['selling_price'] ?? json['sell_price'] ?? json['price'],
      ),
      wholesalePrice: _toDouble(json['wholesale_price']),
      dealerPrice: _toDouble(json['dealer_price']),
      mrp: _toDouble(json['mrp']),
      discountPercent: _toDouble(
        json['discount_percent'] ??
            json['discount_percentage'] ??
            json['discount'],
      ),
      gstRate: _toInt(
        json['gst_rate'] ??
            json['tax_rate'] ??
            json['tax_percentage'] ??
            json['gst_percentage'],
      ),
      taxType: _toStr(json['tax_type'], 'Tax Inclusive'),
      stockQuantity: _toInt(
        json['stock_quantity'] ?? json['stock'] ?? json['quantity'],
      ),
      minStockLevel: _toInt(
        json['min_stock_level'] ??
            json['min_stock'] ??
            json['low_stock_threshold'],
      ),
      reorderLevel: _toInt(json['reorder_level'] ?? json['reorder_stock']),
      damagedQuantity: _toInt(
        json['damaged_quantity'] ?? json['damaged_stock'],
      ),
      expiredQuantity: _toInt(
        json['expired_quantity'] ?? json['expired_stock'],
      ),
      isUnlimited: _toBool(json['is_unlimited']),
      warehouseId: parsedWhId,
      warehouseName: resolvedWhName,
      imageUrl: _toStr(json['image_url'] ?? json['image']),
    );
  }

  Map<String, dynamic> toApiPayload({int? overrideStockQuantity}) {
    final effectiveQty = overrideStockQuantity ?? stockQuantity;
    final effectiveStatus = isUnlimited
        ? 'Unlimited'
        : (effectiveQty <= 0
            ? 'Out of Stock'
            : (effectiveQty <= minStockLevel ? 'Low Stock' : 'In Stock'));
    final effectiveUnit = unit.isNotEmpty ? unit : 'pcs';

    final map = <String, dynamic>{
      'name': name,
      'display_name': name,
      'short_name': shortName.isNotEmpty ? shortName : name,
      if (sku.isNotEmpty) 'sku': sku,
      if (barcode.isNotEmpty) 'barcode': barcode,
      if (hsnCode.isNotEmpty) 'hsn_code': hsnCode,
      if (category.isNotEmpty) 'category': category,
      if (categoryId != null) 'category_id': categoryId,
      if (brand.isNotEmpty) 'brand': brand,
      'product_type': productType.isNotEmpty ? productType : 'product',
      'unit': effectiveUnit,
      'primary_unit': effectiveUnit,
      'purchase_price': purchasePrice,
      'selling_price': sellingPrice,
      'price': sellingPrice,
      'wholesale_price': wholesalePrice,
      'dealer_price': dealerPrice,
      'mrp': mrp > 0 ? mrp : sellingPrice,
      'discount_percentage': discountPercent,
      'discount': discountPercent,
      'gst_rate': gstRate,
      'gst_percentage': gstRate,
      'tax_percentage': gstRate,
      'tax_type': taxType.isNotEmpty ? taxType : 'inclusive',
      'quantity': effectiveQty,
      'stock': '$effectiveQty',
      'stock_quantity': effectiveQty,
      'status': effectiveStatus,
      'stock_status': effectiveStatus,
      'min_stock_level': minStockLevel,
      'min_stock': minStockLevel,
      'low_stock_threshold': minStockLevel,
      'reorder_level': reorderLevel,
      'damaged_stock': damagedQuantity,
      'expired_stock': expiredQuantity,
      'is_unlimited': isUnlimited,
      if (warehouseId != null) 'warehouse_id': warehouseId,
      if (warehouseName.isNotEmpty) 'warehouse': warehouseName,
      if (imageUrl.isNotEmpty) 'image_url': imageUrl,
    };
    return map;
  }

  ProductModel copyWith({
    String? id,
    String? name,
    String? shortName,
    String? sku,
    String? code,
    String? barcode,
    String? hsnCode,
    String? category,
    int? categoryId,
    String? subcategory,
    String? brand,
    String? unit,
    String? productType,
    double? purchasePrice,
    double? sellingPrice,
    double? wholesalePrice,
    double? dealerPrice,
    double? mrp,
    double? discountPercent,
    int? gstRate,
    String? taxType,
    int? stockQuantity,
    int? minStockLevel,
    int? reorderLevel,
    int? damagedQuantity,
    int? expiredQuantity,
    bool? isUnlimited,
    int? warehouseId,
    String? warehouseName,
    String? imageUrl,
  }) {
    return ProductModel(
      id: id ?? this.id,
      name: name ?? this.name,
      shortName: shortName ?? this.shortName,
      sku: sku ?? this.sku,
      code: code ?? this.code,
      barcode: barcode ?? this.barcode,
      hsnCode: hsnCode ?? this.hsnCode,
      category: category ?? this.category,
      categoryId: categoryId ?? this.categoryId,
      subcategory: subcategory ?? this.subcategory,
      brand: brand ?? this.brand,
      unit: unit ?? this.unit,
      productType: productType ?? this.productType,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      wholesalePrice: wholesalePrice ?? this.wholesalePrice,
      dealerPrice: dealerPrice ?? this.dealerPrice,
      mrp: mrp ?? this.mrp,
      discountPercent: discountPercent ?? this.discountPercent,
      gstRate: gstRate ?? this.gstRate,
      taxType: taxType ?? this.taxType,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      minStockLevel: minStockLevel ?? this.minStockLevel,
      reorderLevel: reorderLevel ?? this.reorderLevel,
      damagedQuantity: damagedQuantity ?? this.damagedQuantity,
      expiredQuantity: expiredQuantity ?? this.expiredQuantity,
      isUnlimited: isUnlimited ?? this.isUnlimited,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseName: warehouseName ?? this.warehouseName,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}

@immutable
class ProductDashboardSummaryModel {
  final int totalProducts;
  final int lowStockCount;
  final double totalPhysicalUnits;
  final double stockValuation;

  const ProductDashboardSummaryModel({
    this.totalProducts = 0,
    this.lowStockCount = 0,
    this.totalPhysicalUnits = 0.0,
    this.stockValuation = 0.0,
  });

  factory ProductDashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    return ProductDashboardSummaryModel(
      totalProducts: _toInt(
        json['total_products'] ??
            json['product_count'] ??
            json['totalProducts'],
      ),
      lowStockCount: _toInt(json['low_stock_count'] ?? json['lowStockCount']),
      totalPhysicalUnits: _toDouble(
        json['total_physical_units'] ?? json['totalPhysicalUnits'],
      ),
      stockValuation: _toDouble(
        json['stock_valuation'] ??
            json['total_inventory_value'] ??
            json['stockValuation'],
      ),
    );
  }
}

@immutable
class PaginatedProductsResult {
  final List<ProductModel> products;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const PaginatedProductsResult({
    required this.products,
    this.total = 0,
    this.page = 1,
    this.limit = 50,
    this.totalPages = 1,
  });
}

@immutable
class HsnSearchResultModel {
  final String hsnCode;
  final String description;
  final int gstRate;

  const HsnSearchResultModel({
    required this.hsnCode,
    this.description = '',
    this.gstRate = 0,
  });

  factory HsnSearchResultModel.fromJson(Map<String, dynamic> json) {
    return HsnSearchResultModel(
      hsnCode: _toStr(json['hsn_code'] ?? json['code']),
      description: _toStr(json['description'] ?? json['desc']),
      gstRate: _toInt(json['gst_rate'] ?? json['tax_rate']),
    );
  }
}

@immutable
class ProductCategoryOption {
  final int? id;
  final String name;

  const ProductCategoryOption({this.id, required this.name});

  factory ProductCategoryOption.fromJson(Map<String, dynamic> json) {
    final idRaw = json['id'] ?? json['category_id'];
    return ProductCategoryOption(
      id: idRaw != null ? _toInt(idRaw) : null,
      name: _toStr(json['name'] ?? json['category_name'], 'Uncategorized'),
    );
  }
}

@immutable
class ProductWarehouseOption {
  final int id;
  final String name;

  const ProductWarehouseOption({required this.id, required this.name});

  factory ProductWarehouseOption.fromJson(Map<String, dynamic> json) {
    return ProductWarehouseOption(
      id: _toInt(json['id'] ?? json['warehouse_id']),
      name: _toStr(json['name'] ?? json['warehouse_name'], 'Warehouse'),
    );
  }
}

@immutable
class ProductImportResultModel {
  final int imported;
  final int failed;
  final String message;

  const ProductImportResultModel({
    this.imported = 0,
    this.failed = 0,
    this.message = '',
  });

  factory ProductImportResultModel.fromJson(Map<String, dynamic> json) {
    return ProductImportResultModel(
      imported: _toInt(json['imported']),
      failed: _toInt(json['failed']),
      message: _toStr(json['message']),
    );
  }
}

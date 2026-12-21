class BarcodeProductModel {
  final String id;
  final String name;
  final String sku;
  final String barcode;
  final double? sellingPrice;
  final double? mrp;

  const BarcodeProductModel({
    required this.id,
    required this.name,
    this.sku = '',
    this.barcode = '',
    this.sellingPrice,
    this.mrp,
  });

  bool get hasAssignedBarcode => barcode.trim().isNotEmpty;

  /// Returns the product's actual barcode when assigned; otherwise falls back
  /// to SKU or ID only as an explicit display/label identifier.
  String get defaultLabelCode => hasAssignedBarcode
      ? barcode.trim()
      : (sku.trim().isNotEmpty ? sku.trim() : id);

  factory BarcodeProductModel.fromJson(Map<String, dynamic> json) {
    return BarcodeProductModel(
      id: (json['id'] ?? json['_id'] ?? '').toString().trim(),
      name: (json['name'] ?? json['product_name'] ?? '').toString().trim(),
      sku: (json['sku'] ?? '').toString().trim(),
      barcode: (json['barcode'] ?? '').toString().trim(),
      sellingPrice: _toDouble(
        json['selling_price'] ?? json['sellingPrice'] ?? json['price'],
      ),
      mrp: _toDouble(json['mrp'] ?? json['original_mrp']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'sku': sku,
      'barcode': barcode,
      if (sellingPrice != null) 'selling_price': sellingPrice,
      if (mrp != null) 'mrp': mrp,
    };
  }

  BarcodeProductModel copyWith({
    String? id,
    String? name,
    String? sku,
    String? barcode,
    double? sellingPrice,
    double? mrp,
  }) {
    return BarcodeProductModel(
      id: id ?? this.id,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      mrp: mrp ?? this.mrp,
    );
  }
}

class BarcodeAssignResult {
  final String id;
  final String barcode;
  final String message;

  const BarcodeAssignResult({
    required this.id,
    required this.barcode,
    this.message = 'Barcode assigned successfully',
  });

  factory BarcodeAssignResult.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    final data = rawData is Map
        ? Map<String, dynamic>.from(rawData)
        : <String, dynamic>{};
    return BarcodeAssignResult(
      id: (data['id'] ?? json['id'] ?? '').toString().trim(),
      barcode: (data['barcode'] ?? json['barcode'] ?? '').toString().trim(),
      message: (json['message'] ?? 'Barcode assigned successfully').toString(),
    );
  }
}

class BarcodeProductsPageResult {
  final List<BarcodeProductModel> products;
  final int? totalCount;
  final bool hasMore;
  final bool fromCache304;

  const BarcodeProductsPageResult({
    required this.products,
    this.totalCount,
    this.hasMore = false,
    this.fromCache304 = false,
  });

  BarcodeProductsPageResult copyWith({
    List<BarcodeProductModel>? products,
    int? totalCount,
    bool? hasMore,
    bool? fromCache304,
  }) {
    return BarcodeProductsPageResult(
      products: products ?? this.products,
      totalCount: totalCount ?? this.totalCount,
      hasMore: hasMore ?? this.hasMore,
      fromCache304: fromCache304 ?? this.fromCache304,
    );
  }
}

class BarcodeBackfillResult {
  final int updatedCount;
  final String? message;

  const BarcodeBackfillResult({
    required this.updatedCount,
    this.message,
  });

  factory BarcodeBackfillResult.fromJson(Map<String, dynamic> json) {
    final data = json['data'];
    final nestedUpdated = data is Map ? data['updated_count'] ?? data['updatedCount'] : null;
    return BarcodeBackfillResult(
      updatedCount: _toInt(
            json['updated_count'] ?? json['updatedCount'] ?? nestedUpdated,
          ) ??
          0,
      message: json['message']?.toString(),
    );
  }
}

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}

double? _toDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value.isFinite ? value : null;
  if (value is num) {
    final d = value.toDouble();
    return d.isFinite ? d : null;
  }
  final parsed = double.tryParse(value.toString().trim());
  return (parsed != null && parsed.isFinite) ? parsed : null;
}

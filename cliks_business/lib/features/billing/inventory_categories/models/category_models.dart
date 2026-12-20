import 'package:flutter/foundation.dart';

int _toInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().trim()) ?? fallback;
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

bool _toActiveBool(dynamic v, [bool fallback = true]) {
  if (v == null) return fallback;
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = v.toString().trim().toLowerCase();
  if (s == '1' || s == 'true' || s == 'active') return true;
  if (s == '0' || s == 'false' || s == 'inactive') return false;
  return fallback;
}

@immutable
class CategoryModel {
  final String id;
  final String categoryName;
  final String? parentId;
  final String description;
  final String? imageUrl;
  final bool isActive;
  final int? backendProductCount;

  const CategoryModel({
    required this.id,
    required this.categoryName,
    this.parentId,
    this.description = '',
    this.imageUrl,
    this.isActive = true,
    this.backendProductCount,
  });

  bool get isMainCategory => parentId == null || parentId!.isEmpty;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final id = _toStr(json['id'] ?? json['_id'] ?? json['category_id']);
    final rawParent = json['parent_id'] ?? json['parentId'];
    final parentStr = rawParent == null ? null : _toStr(rawParent);
    final img = _toStr(json['image_url'] ?? json['image']);

    return CategoryModel(
      id: id,
      categoryName: _toStr(
        json['category_name'] ?? json['name'],
        'Unnamed Category',
      ),
      parentId: (parentStr == null || parentStr.isEmpty || parentStr == 'null')
          ? null
          : parentStr,
      description: _toStr(json['description']),
      imageUrl: img.isEmpty ? null : img,
      isActive: _toActiveBool(json['is_active'] ?? json['status'], true),
      backendProductCount: json.containsKey('product_count')
          ? _toInt(json['product_count'])
          : (json.containsKey('products_count')
              ? _toInt(json['products_count'])
              : null),
    );
  }

  CategoryModel copyWith({
    String? id,
    String? categoryName,
    String? parentId,
    bool clearParentId = false,
    String? description,
    String? imageUrl,
    bool clearImageUrl = false,
    bool? isActive,
    int? backendProductCount,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      categoryName: categoryName ?? this.categoryName,
      parentId: clearParentId ? null : (parentId ?? this.parentId),
      description: description ?? this.description,
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      isActive: isActive ?? this.isActive,
      backendProductCount: backendProductCount ?? this.backendProductCount,
    );
  }

  /// Normalizes `GET /products/categories` response (`{ categories: [...], groups: [...] }`)
  /// into a deduplicated flat list without duplicating subcategories from `groups`.
  static List<CategoryModel> normalizeListResponse(dynamic rawData) {
    final byId = <String, CategoryModel>{};

    void addOrMerge(CategoryModel item) {
      if (item.id.isEmpty) return;
      final existing = byId[item.id];
      if (existing == null) {
        byId[item.id] = item;
      } else {
        byId[item.id] = existing.copyWith(
          categoryName: item.categoryName.isNotEmpty
              ? item.categoryName
              : existing.categoryName,
          parentId: item.parentId ?? existing.parentId,
          description: item.description.isNotEmpty
              ? item.description
              : existing.description,
          imageUrl: item.imageUrl ?? existing.imageUrl,
          isActive: item.isActive,
          backendProductCount:
              item.backendProductCount ?? existing.backendProductCount,
        );
      }
    }

    if (rawData is List) {
      for (final e in rawData.whereType<Map>()) {
        addOrMerge(CategoryModel.fromJson(Map<String, dynamic>.from(e)));
      }
      return byId.values.toList();
    }

    if (rawData is Map) {
      final map = Map<String, dynamic>.from(rawData);
      final cats = map['categories'];
      if (cats is List) {
        for (final e in cats.whereType<Map>()) {
          addOrMerge(CategoryModel.fromJson(Map<String, dynamic>.from(e)));
        }
      }

      // Only enrich from groups; deduplication by ID prevents duplicate entries
      final groups = map['groups'];
      if (groups is List) {
        for (final g in groups.whereType<Map>()) {
          final gm = Map<String, dynamic>.from(g);
          final parent = CategoryModel.fromJson(gm);
          addOrMerge(parent);
          final subs = gm['subcategories'];
          if (subs is List) {
            for (final s in subs.whereType<Map>()) {
              final sm = Map<String, dynamic>.from(s);
              if (sm['parent_id'] == null && parent.id.isNotEmpty) {
                sm['parent_id'] = parent.id;
              }
              addOrMerge(CategoryModel.fromJson(sm));
            }
          }
        }
      }
    }

    return byId.values.toList();
  }
}

@immutable
class CategoryProductItem {
  final String id;
  final String name;
  final String sku;
  final double sellingPrice;
  final int stockQuantity;
  final String unit;
  final String? categoryId;
  final String categoryName;

  const CategoryProductItem({
    required this.id,
    required this.name,
    this.sku = '',
    this.sellingPrice = 0.0,
    this.stockQuantity = 0,
    this.unit = 'PCS',
    this.categoryId,
    this.categoryName = '',
  });

  bool get isUncategorized =>
      (categoryId == null || categoryId!.isEmpty) &&
      (categoryName.isEmpty ||
          categoryName.toLowerCase() == 'uncategorized');

  factory CategoryProductItem.fromJson(Map<String, dynamic> json) {
    final rawCatId = json['category_id'];
    final catIdStr = rawCatId == null ? null : _toStr(rawCatId);
    return CategoryProductItem(
      id: _toStr(json['id'] ?? json['_id']),
      name: _toStr(json['name'] ?? json['product_name'], 'Unnamed Product'),
      sku: _toStr(json['sku']),
      sellingPrice: _toDouble(json['selling_price'] ?? json['price']),
      stockQuantity: _toInt(json['stock_quantity'] ?? json['stock']),
      unit: _toStr(json['unit'], 'PCS'),
      categoryId:
          (catIdStr == null || catIdStr.isEmpty || catIdStr == 'null')
              ? null
              : catIdStr,
      categoryName: _toStr(json['category'] ?? json['category_name']),
    );
  }
}

@immutable
class CategoryProductsFetchResult {
  final List<CategoryProductItem> products;
  final int totalCatalogProducts;

  const CategoryProductsFetchResult({
    this.products = const [],
    this.totalCatalogProducts = 0,
  });
}

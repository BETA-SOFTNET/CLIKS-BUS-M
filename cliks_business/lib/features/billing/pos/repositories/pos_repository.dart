import 'package:flutter/material.dart';
import '../../widgets/pos_settings_dialog.dart';
import '../models/pos_models.dart';
import '../services/pos_api_service.dart';

class PosRepository {
  final PosApiService _api;

  PosRepository({PosApiService? apiService})
      : _api = apiService ?? PosApiService();

  Map<String, String>? _branchQuery({
    String? branchId,
    Map<String, String>? extra,
  }) {
    final qp = <String, String>{};
    final cleanBranch = PosApiService.sanitizeBranchId(branchId);
    if (cleanBranch != null) qp['branch_id'] = cleanBranch;
    if (extra != null) {
      extra.forEach((k, v) {
        if (v.trim().isNotEmpty) qp[k] = v.trim();
      });
    }
    return qp.isEmpty ? null : qp;
  }

  List<Map<String, dynamic>> _extractList(dynamic raw, [List<String> keys = const []]) {
    if (raw is List) {
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    if (raw is Map) {
      for (final k in keys) {
        if (raw[k] is List) {
          return (raw[k] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
      for (final k in ['data', 'items', 'rows', 'results']) {
        if (raw[k] is List) {
          return (raw[k] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
      if (raw['data'] is Map) {
        return _extractList(raw['data'], keys);
      }
    }
    return const [];
  }

  // ==================== 1. CATALOG, CATEGORIES, WAREHOUSES & STOCK ====================

  Future<PosPaginatedProducts> fetchProducts({
    int page = 1,
    int limit = 500,
    String search = '',
    String category = '',
    String? branchId,
    String? accountEmail,
  }) async {
    final decoded = await _api.get(
      '/products',
      branchId: branchId,
      accountEmail: accountEmail,
      unwrapData: false,
      queryParameters: _branchQuery(
        branchId: branchId,
        extra: {
          'page': '$page',
          'limit': '$limit',
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (category.trim().isNotEmpty &&
              category.trim().toLowerCase() != 'all' &&
              category.trim().toLowerCase() != 'all categories')
            'category': category.trim(),
        },
      ),
    );

    final rawList = _extractList(decoded, const ['products']);
    final products = rawList.map(PosProductModel.fromJson).toList();
    int total = products.length;
    if (decoded is Map && decoded['meta'] is Map) {
      final meta = decoded['meta'] as Map;
      final t = meta['total'];
      if (t is num) total = t.toInt();
    }
    return PosPaginatedProducts(
      products: products,
      total: total,
      page: page,
      limit: limit,
    );
  }

  Future<List<PosCategoryModel>> fetchCategories({
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.get(
      '/products/categories',
      branchId: branchId,
      accountEmail: accountEmail,
      queryParameters: _branchQuery(branchId: branchId),
    );
    return _extractList(data, const ['categories'])
        .map(PosCategoryModel.fromJson)
        .where((c) => c.name.isNotEmpty)
        .toList();
  }

  Future<List<PosWarehouseModel>> fetchWarehouses({
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.get(
      '/warehouses',
      branchId: branchId,
      accountEmail: accountEmail,
      queryParameters: _branchQuery(branchId: branchId),
    );
    return _extractList(data, const ['warehouses'])
        .map(PosWarehouseModel.fromJson)
        .where((w) => w.name.isNotEmpty)
        .toList();
  }

  /// Fetches warehouse-specific stock quantities keyed by product_id.
  Future<Map<String, int>> fetchWarehouseStock({
    required String warehouseId,
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.get(
      '/stocks',
      branchId: branchId,
      accountEmail: accountEmail,
      queryParameters: _branchQuery(
        branchId: branchId,
        extra: {'warehouse_id': warehouseId},
      ),
    );
    final rows = _extractList(data, const ['stocks', 'items']);
    final result = <String, int>{};
    for (final r in rows) {
      final pid = (r['product_id'] ?? r['productId'] ?? r['id'])?.toString().trim() ?? '';
      if (pid.isEmpty) continue;
      final qtyRaw = r['quantity'] ?? r['stock_quantity'] ?? r['available_quantity'] ?? r['stock'] ?? 0;
      final qty = qtyRaw is num ? qtyRaw.toInt() : (int.tryParse(qtyRaw.toString()) ?? 0);
      result[pid] = (result[pid] ?? 0) + qty;
    }
    return result;
  }

  Future<PosProductModel> createProduct({
    required String name,
    required String barcode,
    required String category,
    required double sellingPrice,
    required double purchasePrice,
    required double gstRate,
    required int stockQuantity,
    String imageUrl = '',
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.post(
      '/products',
      branchId: branchId,
      accountEmail: accountEmail,
      body: {
        'name': name.trim(),
        if (barcode.trim().isNotEmpty) 'barcode': barcode.trim(),
        if (category.trim().isNotEmpty) 'category': category.trim(),
        'selling_price': sellingPrice,
        'purchase_price': purchasePrice,
        'gst_rate': gstRate,
        'stock_quantity': stockQuantity,
        if (imageUrl.trim().isNotEmpty) 'image_url': imageUrl.trim(),
      },
    );
    if (data is Map<String, dynamic>) {
      return PosProductModel.fromJson(data);
    }
    return PosProductModel(
      id: '',
      name: name.trim(),
      sku: barcode.trim(),
      barcode: barcode.trim(),
      category: category.trim(),
      sellingPrice: sellingPrice,
      purchasePrice: purchasePrice,
      gstRate: gstRate,
      stockQuantity: stockQuantity,
      imageUrl: imageUrl.trim(),
    );
  }

  Future<int> adjustStock({
    required String stockId,
    required dynamic productId,
    required String adjustmentType,
    required int quantity,
    required String reason,
    String? branchId,
    String? accountEmail,
  }) async {
    final normalizedPid = int.tryParse(productId.toString()) ?? productId;
    final lowerType = adjustmentType.trim().toLowerCase();
    final normalizedType = (lowerType == 'in' || lowerType == 'increase')
        ? 'increase'
        : (lowerType == 'out' || lowerType == 'decrease')
            ? 'decrease'
            : lowerType;

    final signedDelta = normalizedType == 'decrease' ? -quantity : quantity;

    final body = {
      'delta': signedDelta,
      'product_id': normalizedPid,
      'adjustment_type': normalizedType,
      'quantity': quantity,
      if (reason.trim().isNotEmpty) 'reason': reason.trim(),
    };

    final targetId = stockId.trim().isNotEmpty
        ? stockId.trim()
        : normalizedPid.toString();

    dynamic data;
    try {
      data = await _api.patch(
        '/stock/$targetId/adjust-quantity',
        branchId: branchId,
        accountEmail: accountEmail,
        body: body,
      );
    } on PosApiException catch (e) {
      if (!e.isNotFound || targetId == normalizedPid.toString()) rethrow;
      data = await _api.patch(
        '/stock/$normalizedPid/adjust-quantity',
        branchId: branchId,
        accountEmail: accountEmail,
        body: body,
      );
    }
    if (data is Map &&
        (data['new_quantity'] ?? data['quantity']) is num) {
      return ((data['new_quantity'] ?? data['quantity']) as num).toInt();
    }
    if (data is Map && data['quantity'] != null) {
      return int.tryParse(data['quantity'].toString()) ?? 0;
    }
    return 0;
  }

  // ==================== 2. CUSTOMERS & LOYALTY ====================

  Future<List<PosCustomerModel>> fetchCustomers({
    String search = '',
    String? branchId,
    String? accountEmail,
  }) async {
    Future<List<PosCustomerModel>> fetchFromCustomers() async {
      final data = await _api.get(
        '/customers',
        branchId: branchId,
        accountEmail: accountEmail,
        unwrapData: false,
        queryParameters: _branchQuery(
          branchId: branchId,
          extra: {
            if (search.trim().isNotEmpty) 'search': search.trim(),
          },
        ),
      );
      return _extractList(
        data,
        const ['customers', 'items', 'rows', 'records'],
      ).map(PosCustomerModel.fromJson).toList();
    }

    Future<List<PosCustomerModel>> fetchFromLoyalty() async {
      try {
        final loyaltyData = await _api.get(
          '/loyalty/customers',
          branchId: branchId,
          accountEmail: accountEmail,
          unwrapData: false,
          queryParameters: _branchQuery(
            branchId: branchId,
            extra: {
              'page': '1',
              'limit': '100',
              if (search.trim().isNotEmpty) 'search': search.trim(),
            },
          ),
        );
        return _extractList(
          loyaltyData,
          const ['customers', 'items', 'rows'],
        ).map(PosCustomerModel.fromJson).toList();
      } catch (_) {
        return const [];
      }
    }

    try {
      final results = await Future.wait([
        fetchFromCustomers(),
        fetchFromLoyalty(),
      ]);
      final baseList = results[0];
      final loyaltyList = results[1];
      if (loyaltyList.isEmpty) return baseList;

      final byId = <String, int>{};
      final byPhone = <String, int>{};
      final byEmail = <String, int>{};
      final byName = <String, int>{};
      for (final lc in loyaltyList) {
        if (lc.id.isNotEmpty) byId[lc.id] = lc.pointsBalance;
        if (lc.phone.trim().isNotEmpty) byPhone[lc.phone.trim()] = lc.pointsBalance;
        if (lc.email.trim().isNotEmpty) {
          byEmail[lc.email.trim().toLowerCase()] = lc.pointsBalance;
        }
        if (lc.name.trim().isNotEmpty) {
          byName[lc.name.trim().toLowerCase()] = lc.pointsBalance;
        }
      }

      return baseList.map((c) {
        if (c.pointsBalance > 0) return c;
        final pts = byId[c.id] ??
            byPhone[c.phone.trim()] ??
            byEmail[c.email.trim().toLowerCase()] ??
            byName[c.name.trim().toLowerCase()];
        if (pts == null || pts == 0) return c;
        return PosCustomerModel(
          id: c.id,
          custCode: c.custCode,
          name: c.name,
          phone: c.phone,
          email: c.email,
          bnxmail: c.bnxmail,
          gstin: c.gstin,
          address: c.address,
          pointsBalance: pts,
          creditLimit: c.creditLimit,
          outstandingBalance: c.outstandingBalance,
        );
      }).toList();
    } on PosApiException {
      return fetchFromLoyalty();
    }
  }

  Future<PosCustomerModel?> lookupCustomerByBnxMail({
    required String email,
    String? query,
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final q = (query ?? email).trim();
      final params = <String, String>{
        if (email.trim().isNotEmpty) 'email': email.trim(),
        if (q.isNotEmpty) 'query': q,
      };
      if (params.isEmpty) return null;
      final data = await _api.get(
        '/customers/lookup',
        branchId: branchId,
        accountEmail: accountEmail,
        queryParameters: params,
      );
      if (data is Map<String, dynamic>) {
        if (data['exists'] == false) return null;
        return PosCustomerModel.fromJson(data);
      }
      return null;
    } on PosApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  Future<PosCustomerModel> createCustomer({
    required String name,
    String phone = '',
    String email = '',
    String bnxmail = '',
    String gstin = '',
    String address = '',
    double creditLimit = 50000,
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.post(
      '/customers',
      branchId: branchId,
      accountEmail: accountEmail,
      body: {
        'name': name.trim(),
        if (phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (email.trim().isNotEmpty) 'email': email.trim(),
        if (bnxmail.trim().isNotEmpty) 'bnxmail': bnxmail.trim(),
        if (gstin.trim().isNotEmpty) 'gstin': gstin.trim(),
        if (address.trim().isNotEmpty) 'address': address.trim(),
        'opening_balance': 0,
        'credit_limit': creditLimit,
      },
    );
    if (data is Map<String, dynamic>) {
      return PosCustomerModel.fromJson(data);
    }
    return PosCustomerModel(id: '', custCode: '', name: name.trim());
  }

  Future<void> syncCustomerLoyaltyPoints({
    required String customerId,
    required int loyaltyPoints,
    String? branchId,
    String? accountEmail,
  }) async {
    final cleanId = customerId.trim();
    if (cleanId.isEmpty) return;
    try {
      await _api.patch(
        '/customers/$cleanId',
        branchId: branchId,
        accountEmail: accountEmail,
        body: {'loyalty_points': loyaltyPoints},
      );
    } catch (_) {}
  }

  Future<PosLoyaltySettingsModel> fetchLoyaltySettings({
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final data = await _api.get(
        '/loyalty/program-settings',
        branchId: branchId,
        accountEmail: accountEmail,
        queryParameters: _branchQuery(branchId: branchId),
      );
      if (data is Map<String, dynamic>) {
        return PosLoyaltySettingsModel.fromJson(data);
      }
      return const PosLoyaltySettingsModel();
    } on PosApiException catch (e) {
      if (e.isNotFound) return const PosLoyaltySettingsModel();
      rethrow;
    }
  }

  Future<int?> fetchCustomerLoyaltyBalance({
    required String search,
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final data = await _api.get(
        '/loyalty/customers',
        branchId: branchId,
        accountEmail: accountEmail,
        queryParameters: {'search': search.trim(), 'page': '1', 'limit': '20'},
      );
      final list = _extractList(data, const ['customers']);
      if (list.isEmpty) return null;
      final pts = list.first['points_balance'] ??
          list.first['loyalty_points'] ??
          list.first['points'] ??
          0;
      return pts is num ? pts.toInt() : int.tryParse(pts.toString());
    } on PosApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  // ==================== 3. POS SESSION & HELD CARTS ====================

  Future<PosSessionModel> fetchSession({
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final data = await _api.get(
        '/pos/session',
        branchId: branchId,
        accountEmail: accountEmail,
        queryParameters: _branchQuery(branchId: branchId),
      );
      if (data is Map<String, dynamic>) {
        return PosSessionModel.fromJson(data);
      }
      return const PosSessionModel();
    } on PosApiException catch (e) {
      if (e.isNotFound) return const PosSessionModel();
      rethrow;
    }
  }

  Future<String> holdCart({
    required List<Map<String, dynamic>> cart,
    String? customerId,
    required String label,
    String? branchId,
    String? accountEmail,
  }) async {
    final normalizedCustId = customerId != null && customerId.isNotEmpty
        ? (int.tryParse(customerId) ?? customerId)
        : null;
    final data = await _api.post(
      '/pos/session',
      branchId: branchId,
      accountEmail: accountEmail,
      body: {
        'cart': cart,
        'customer_id': ?normalizedCustId,
        'label': label,
        'name': label,
      },
    );
    if (data is Map && data['id'] != null) {
      return data['id'].toString();
    }
    return '';
  }

  Future<void> syncSession({
    required List<Map<String, dynamic>> cart,
    required List<PosHeldCartModel> heldCarts,
    String? customerId,
    double? discountValue,
    bool? isDiscountPercent,
    int? loyaltyPointsRedeemed,
    String? branchId,
    String? accountEmail,
  }) async {
    try {
      final normalizedCustId = customerId != null && customerId.isNotEmpty
          ? (int.tryParse(customerId) ?? customerId)
          : null;
      await _api.post(
        '/pos/session',
        branchId: branchId,
        accountEmail: accountEmail,
        body: {
          'cart': cart,
          'held_carts': heldCarts.map((h) => h.toJson()).toList(),
          'customer_id': ?normalizedCustId,
          'discount_value': ?discountValue,
          'is_discount_percent': ?isDiscountPercent,
          'loyalty_points_redeemed': ?loyaltyPointsRedeemed,
        },
      );
    } on PosApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  Future<void> deleteHeldCart({
    required String heldId,
    String? branchId,
    String? accountEmail,
  }) async {
    await _api.delete(
      '/pos/session/held/$heldId',
      branchId: branchId,
      accountEmail: accountEmail,
    );
  }

  Future<void> clearSession({
    String? branchId,
    String? accountEmail,
  }) async {
    await _api.delete(
      '/pos/session',
      branchId: branchId,
      accountEmail: accountEmail,
    );
  }

  // ==================== 4. CHECKOUT, ORDERS, SUMMARY & ANALYTICS ====================

  Future<PosOrderModel> checkout({
    String? customerId,
    required String customerName,
    required String paymentMode,
    List<Map<String, dynamic>>? paymentSplits,
    required double subtotal,
    required double discountAmount,
    required double taxTotal,
    required double grandTotal,
    required double amountPaid,
    int loyaltyPointsRedeemed = 0,
    required List<Map<String, dynamic>> items,
    String? warehouseId,
    String? branchId,
    String? accountEmail,
  }) async {
    final normalizedCustId = customerId != null && customerId.isNotEmpty
        ? (int.tryParse(customerId) ?? customerId)
        : null;
    final normalizedWhId = warehouseId != null && warehouseId.isNotEmpty
        ? (int.tryParse(warehouseId) ?? warehouseId)
        : null;

    final body = <String, dynamic>{
      'customer_id': ?normalizedCustId,
      'customer_name': customerName,
      'payment_mode': paymentMode,
      if (paymentSplits != null && paymentSplits.isNotEmpty)
        'payment_splits': paymentSplits,
      'subtotal': double.parse(subtotal.toStringAsFixed(2)),
      'discount_amount': double.parse(discountAmount.toStringAsFixed(2)),
      'tax_total': double.parse(taxTotal.toStringAsFixed(2)),
      'grand_total': double.parse(grandTotal.toStringAsFixed(2)),
      'amount_paid': double.parse(amountPaid.toStringAsFixed(2)),
      'loyalty_points_redeemed': loyaltyPointsRedeemed,
      'warehouse_id': ?normalizedWhId,
      'items': items,
    };

    final data = await _api.post(
      '/pos/checkout',
      branchId: branchId,
      accountEmail: accountEmail,
      body: body,
    );
    if (data is Map<String, dynamic>) {
      return PosOrderModel.fromJson(data);
    }
    return PosOrderModel(
      id: '',
      orderNumber: '',
      customerName: customerName,
      subtotal: subtotal,
      taxTotal: taxTotal,
      discountAmount: discountAmount,
      grandTotal: grandTotal,
      paymentMode: paymentMode,
      status: 'completed',
      createdAt: DateTime.now(),
    );
  }

  Future<List<PosOrderModel>> fetchOrders({
    int page = 1,
    int limit = 50,
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.get(
      '/pos/orders',
      branchId: branchId,
      accountEmail: accountEmail,
      queryParameters: _branchQuery(
        branchId: branchId,
        extra: {'page': '$page', 'limit': '$limit'},
      ),
    );
    return _extractList(
      data,
      const ['orders', 'invoices', 'items', 'records', 'rows'],
    ).map(PosOrderModel.fromJson).toList();
  }

  Future<PosTodaySummaryModel> fetchTodaySummary({
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.get(
      '/pos/today-summary',
      branchId: branchId,
      accountEmail: accountEmail,
      queryParameters: _branchQuery(branchId: branchId),
    );
    if (data is Map<String, dynamic>) {
      return PosTodaySummaryModel.fromJson(data);
    }
    return const PosTodaySummaryModel();
  }

  Future<PosProductAnalyticsModel> fetchProductAnalytics({
    required String productId,
    String range = '30d',
    String? branchId,
    String? accountEmail,
  }) async {
    final data = await _api.get(
      '/pos/product-analytics/$productId',
      branchId: branchId,
      accountEmail: accountEmail,
      queryParameters: {'range': range},
    );
    if (data is Map<String, dynamic>) {
      return PosProductAnalyticsModel.fromJson(data);
    }
    return const PosProductAnalyticsModel();
  }

  // ==================== 5. POS SETTINGS (PROGRAM SETTINGS + NORMAL SETTINGS) ====================

  static Color _parseHexColor(dynamic raw, Color fallback) {
    final s = raw?.toString().trim() ?? '';
    if (s.isEmpty) return fallback;
    final clean = s.replaceFirst('#', '');
    final hex = clean.length == 6 ? 'FF$clean' : clean;
    final val = int.tryParse(hex, radix: 16);
    return val != null ? Color(val) : fallback;
  }

  static String _toHexColor(Color c) {
    final rgb = c.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static String _mapPrinterSizeToLabel(String? size) {
    switch (size?.toLowerCase().trim()) {
      case '3inch':
      case '3" (80mm)':
        return '3" (80mm)';
      case '4inch':
      case '4" (100mm)':
        return '4" (100mm)';
      default:
        return '2" (58mm)';
    }
  }

  static String _mapPrinterLabelToSize(String label) {
    if (label.startsWith('3')) return '3inch';
    if (label.startsWith('4')) return '4inch';
    return '2inch';
  }

  Future<PosSystemSettings?> fetchSettings({
    String? branchId,
    String? accountEmail,
  }) async {
    Map<String, dynamic>? programData;
    try {
      final res = await _api.get(
        '/loyalty/program-settings',
        branchId: branchId,
        accountEmail: accountEmail,
        queryParameters: _branchQuery(branchId: branchId),
      );
      if (res is Map<String, dynamic>) {
        programData = res;
      }
    } on PosApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }

    Map<String, dynamic>? normalData;
    try {
      final res = await _api.get(
        '/settings',
        branchId: branchId,
        accountEmail: accountEmail,
        queryParameters: _branchQuery(branchId: branchId),
      );
      if (res is Map<String, dynamic>) {
        normalData = res;
      }
    } on PosApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }

    final merged = <String, dynamic>{
      ...?normalData,
      ...?programData,
    };
    if (merged.isEmpty) return null;

    final rawKioskCfg =
        merged['posKioskConfig'] ?? merged['pos_kiosk_config'];
    final kioskCfg = rawKioskCfg is Map
        ? Map<String, dynamic>.from(rawKioskCfg)
        : const <String, dynamic>{};

    return PosSystemSettings(
      showInternalPosPictures:
          (merged['posShowImages'] ?? merged['pos_show_images']) == true,
      showKioskPictures: kioskCfg['showImages'] != false,
      printerWidth: _mapPrinterSizeToLabel(
        (merged['receiptPrinterSize'] ?? merged['receipt_printer_size'])
            ?.toString(),
      ),
      showItemizedGst:
          (merged['printShowGst'] ?? merged['print_show_gst']) != false,
      showLoyaltyPoints:
          (merged['printShowLoyalty'] ?? merged['print_show_loyalty']) == true,
      showCreditDueBalance:
          (merged['printShowCredit'] ?? merged['print_show_credit']) == true,
      allowCreditSales:
          (merged['posAllowCredit'] ?? merged['pos_allow_credit']) != false,
      kioskModeEnabled:
          (merged['posKioskEnabled'] ?? merged['pos_kiosk_enabled']) == true,
      kioskStoreTitle: kioskCfg['welcomeTitle']?.toString() ?? '',
      kioskSubtitle: kioskCfg['welcomeSubtitle']?.toString() ??
          'Browse our collection, add items to cart, and place your order directly',
      kioskEmoji: kioskCfg['bannerEmoji']?.toString() ?? '🛍️',
      kioskHeaderColor: _parseHexColor(
        kioskCfg['headerBgColor'],
        const Color(0xFF0F172A),
      ),
      kioskAccentColor: _parseHexColor(
        kioskCfg['accentColor'],
        const Color(0xFF2563EB),
      ),
    );
  }

  Future<bool> saveSettings({
    required PosSystemSettings settings,
    String? branchId,
    String? accountEmail,
  }) async {
    final printerSize = _mapPrinterLabelToSize(settings.printerWidth);
    final kioskConfig = <String, dynamic>{
      'welcomeTitle': settings.kioskStoreTitle,
      'welcomeSubtitle': settings.kioskSubtitle,
      'bannerEmoji': settings.kioskEmoji,
      'headerBgColor': _toHexColor(settings.kioskHeaderColor),
      'accentColor': _toHexColor(settings.kioskAccentColor),
      'showImages': settings.showKioskPictures,
    };
    try {
      await _api.patch(
        '/loyalty/program-settings',
        branchId: branchId,
        accountEmail: accountEmail,
        body: {
          'posShowImages': settings.showInternalPosPictures,
          'pos_show_images': settings.showInternalPosPictures,
          'posAllowCredit': settings.allowCreditSales,
          'pos_allow_credit': settings.allowCreditSales,
          'posKioskEnabled': settings.kioskModeEnabled,
          'pos_kiosk_enabled': settings.kioskModeEnabled,
          'receiptPrinterSize': printerSize,
          'receipt_printer_size': printerSize,
          'printShowGst': settings.showItemizedGst,
          'print_show_gst': settings.showItemizedGst,
          'printShowLoyalty': settings.showLoyaltyPoints,
          'print_show_loyalty': settings.showLoyaltyPoints,
          'printShowCredit': settings.showCreditDueBalance,
          'print_show_credit': settings.showCreditDueBalance,
          'posKioskConfig': kioskConfig,
          'pos_kiosk_config': kioskConfig,
        },
      );
      return true;
    } on PosApiException catch (e) {
      if (e.isNotFound) return false;
      rethrow;
    }
  }
}

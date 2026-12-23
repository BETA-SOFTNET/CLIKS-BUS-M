import '../../../settings/data/business_settings_repository.dart';
import '../models/sales_invoice_models.dart';
import '../services/sales_invoice_api_service.dart';

class PaginatedInvoicesResult {
  final List<SalesInvoiceModel> invoices;
  final int total;
  final int page;
  final int limit;
  final bool hasExplicitTotal;

  const PaginatedInvoicesResult({
    required this.invoices,
    required this.total,
    required this.page,
    required this.limit,
    this.hasExplicitTotal = false,
  });
}

/// Repository for Books -> Sales -> Sales Invoice workflows.
class SalesInvoiceRepository {
  final SalesInvoiceApiService _api;

  SalesInvoiceRepository({SalesInvoiceApiService? api})
      : _api = api ?? SalesInvoiceApiService();

  /// `GET /billing/invoices` (single page)
  Future<PaginatedInvoicesResult> fetchInvoicesPage({
    String? accountEmail,
    String? branchId,
    int page = 1,
    int limit = 50,
    String? search,
  }) async {
    final cleanBranch = SalesInvoiceApiService.sanitizeBranchId(branchId);
    final query = <String, String>{
      'branch_id': ?cleanBranch,
      'page': page.toString(),
      'limit': limit.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };

    final raw = await _api.getRaw(
      '/billing/invoices',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParams: query,
    );

    final list = extractInvoiceJsonList(raw).map(SalesInvoiceModel.fromJson).toList();
    int total = list.length;
    bool hasExplicitTotal = false;
    if (raw is Map) {
      final rawMetaTotal = (raw['meta'] is Map
              ? (raw['meta'] as Map)['total']
              : null) ??
          (raw['pagination'] is Map
              ? (raw['pagination'] as Map)['total']
              : null) ??
          raw['total'] ??
          raw['count'];
      if (rawMetaTotal is num) {
        total = rawMetaTotal.toInt();
        hasExplicitTotal = true;
      } else if (rawMetaTotal != null) {
        final parsed = int.tryParse(rawMetaTotal.toString());
        if (parsed != null) {
          total = parsed;
          hasExplicitTotal = true;
        }
      }
    }

    return PaginatedInvoicesResult(
      invoices: list,
      total: total,
      page: page,
      limit: limit,
      hasExplicitTotal: hasExplicitTotal,
    );
  }

  /// Fetches all available pages of `GET /billing/invoices` safely so KPIs and
  /// full CSV exports are never distorted by single-page truncation.
  Future<PaginatedInvoicesResult> fetchAllInvoices({
    String? accountEmail,
    String? branchId,
    String? search,
    int limit = 50,
    int maxPages = 20,
  }) async {
    final first = await fetchInvoicesPage(
      accountEmail: accountEmail,
      branchId: branchId,
      page: 1,
      limit: limit,
      search: search,
    );

    final all = <SalesInvoiceModel>[...first.invoices];
    final seenIds = <String>{
      for (final i in all) i.id.isNotEmpty ? i.id : i.invoiceNumber,
    };

    var lastPageCount = first.invoices.length;
    var page = 2;
    while (page <= maxPages &&
        lastPageCount >= limit &&
        (!first.hasExplicitTotal || all.length < first.total)) {
      final next = await fetchInvoicesPage(
        accountEmail: accountEmail,
        branchId: branchId,
        page: page,
        limit: limit,
        search: search,
      );
      lastPageCount = next.invoices.length;
      if (next.invoices.isEmpty) break;
      var addedAny = false;
      for (final inv in next.invoices) {
        final key = inv.id.isNotEmpty ? inv.id : inv.invoiceNumber;
        if (seenIds.add(key)) {
          all.add(inv);
          addedAny = true;
        }
      }
      if (!addedAny) break;
      page++;
    }

    return PaginatedInvoicesResult(
      invoices: all,
      total: first.total > all.length ? first.total : all.length,
      page: 1,
      limit: limit,
      hasExplicitTotal: first.hasExplicitTotal,
    );
  }

  Future<String?> fetchInvoicePrefix({
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _api.get(
        '/settings',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      if (data is Map<String, dynamic>) {
        final prefix = BusinessSettingsRepository.invoicePrefixFromSettings(
          data,
        );
        if (prefix != null && prefix.isNotEmpty) return prefix;
      }
    } on SalesInvoiceApiException catch (error) {
      if (!error.isNotFound) rethrow;
    }
    return null;
  }

  /// `GET /billing/next-number?type=invoice&prefix=INV`
  Future<String> fetchNextInvoiceNumber({
    String? accountEmail,
    String? branchId,
    String type = 'invoice',
    String prefix = 'INV',
  }) async {
    final data = await _api.get(
      '/billing/next-number',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParams: {'type': type, 'prefix': prefix},
    );
    if (data is Map) {
      final next = (data['next_number'] ??
              data['nextNumber'] ??
              data['number'] ??
              data['invoice_number'] ??
              data['invoiceNumber'])
          ?.toString()
          .trim();
      if (next != null && next.isNotEmpty) return next;
    } else if (data != null && data.toString().trim().isNotEmpty) {
      return data.toString().trim();
    }
    throw const SalesInvoiceApiException(
      statusCode: 500,
      errorCode: 'INVALID_NEXT_NUMBER',
      message: 'Backend did not return a valid next invoice number.',
    );
  }

  /// `POST /billing/invoices`
  Future<SalesInvoiceModel> createInvoice({
    required SalesInvoiceModel invoice,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = SalesInvoiceApiService.sanitizeBranchId(branchId);
    final payload = invoice.toApiPayload(activeBranchId: cleanBranch);
    final data = await _api.post(
      '/billing/invoices',
      accountEmail: accountEmail,
      branchId: branchId,
      body: payload,
    );
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final nested = map['invoice'];
      if (nested is Map) {
        return SalesInvoiceModel.fromJson(Map<String, dynamic>.from(nested));
      }
      if (map.containsKey('id') || map.containsKey('invoice_number')) {
        return SalesInvoiceModel.fromJson(map);
      }
    }
    return invoice;
  }

  /// `PUT /billing/invoices/:id`
  Future<SalesInvoiceModel> updateInvoice({
    required SalesInvoiceModel invoice,
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = SalesInvoiceApiService.sanitizeBranchId(branchId);
    final payload = invoice.toApiPayload(activeBranchId: cleanBranch);
    final data = await _api.put(
      '/billing/invoices/${invoice.id}',
      accountEmail: accountEmail,
      branchId: branchId,
      body: payload,
    );
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final nested = map['invoice'];
      if (nested is Map) {
        return SalesInvoiceModel.fromJson(Map<String, dynamic>.from(nested));
      }
      if (map.containsKey('id') || map.containsKey('invoice_number')) {
        return SalesInvoiceModel.fromJson(map);
      }
    }
    return invoice;
  }

  /// `DELETE /billing/invoices/:id`
  Future<void> deleteInvoice({
    required String invoiceId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/billing/invoices/$invoiceId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  /// `GET /billing/invoices/:id/payments`
  Future<List<InvoicePaymentModel>> fetchInvoicePayments({
    required String invoiceId,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/billing/invoices/$invoiceId/payments',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractInvoiceJsonList(data)
        .map(InvoicePaymentModel.fromJson)
        .toList();
  }

  /// `POST /billing/invoices/:id/payments`
  Future<Map<String, dynamic>> addInvoicePayment({
    required String invoiceId,
    required double amount,
    required String paymentMode,
    required String paymentDate,
    String? referenceNo,
    String? notes,
    String? accountEmail,
    String? branchId,
  }) async {
    final payload = <String, dynamic>{
      'amount': double.parse(amount.toStringAsFixed(2)),
      'payment_mode': paymentMode,
      'payment_date': paymentDate,
      if (referenceNo != null && referenceNo.trim().isNotEmpty)
        'reference_no': referenceNo.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };
    final data = await _api.post(
      '/billing/invoices/$invoiceId/payments',
      accountEmail: accountEmail,
      branchId: branchId,
      body: payload,
    );
    if (data is Map) return Map<String, dynamic>.from(data);
    return {'amount': amount};
  }

  /// Lists sales returns or warranty claims from the shared returns endpoint.
  Future<List<SalesReturnModel>> fetchSalesReturns({
    SalesReturnKind kind = SalesReturnKind.sales,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/returns',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParams: {'type': kind.name},
    );
    return extractInvoiceJsonList(data)
        .map(SalesReturnModel.fromJson)
        .where((record) => kind == SalesReturnKind.warranty
            ? record.isWarranty
            : !record.isPurchaseReturn && !record.isWarranty)
        .toList();
  }

  /// `POST /returns`
  Future<SalesReturnModel> createSalesReturn({
    SalesReturnKind kind = SalesReturnKind.sales,
    required String invoiceId,
    String invoiceNumber = '',
    required String customerId,
    required String customerName,
    required String returnDate,
    required String reason,
    required double totalAmount,
    required List<SalesReturnItemModel> items,
    String? accountEmail,
    String? branchId,
  }) async {
    final amount = double.parse(totalAmount.toStringAsFixed(2));
    final warranty = kind == SalesReturnKind.warranty;
    final product = items.firstOrNull;
    final payload = <String, dynamic>{
      if (!warranty && invoiceId.isNotEmpty)
        'invoice_id': int.tryParse(invoiceId) ?? invoiceId,
      if (customerId.isNotEmpty)
        'customer_id': int.tryParse(customerId) ?? customerId,
      if (invoiceNumber.isNotEmpty) 'invoice_number': invoiceNumber,
      'client_name': customerName,
      'customer_name': customerName,
      if (warranty) 'supplier_name': customerName,
      'return_date': returnDate,
      if (reason.isNotEmpty) 'reason': reason,
      'amount': amount,
      'refund_amount': amount,
      'total_amount': amount,
      'return_type': kind.name,
      if (!warranty) 'type': kind.name,
      if (warranty && product != null) ...{
        'product_name': product.name,
        if (product.serialNumber.isNotEmpty) 'serial_number': product.serialNumber,
        if (product.warrantyPeriod.isNotEmpty) 'warranty_period': product.warrantyPeriod,
      },
      'items': items.map((item) => item.toApiJson(legacySalesFields: !warranty)).toList(),
    };
    final data = await _api.post(
      '/returns',
      accountEmail: accountEmail,
      branchId: branchId,
      body: payload,
    );
    final record = SalesReturnModel.fromJson({
      ...payload,
      if (data is Map) ...Map<String, dynamic>.from(data),
    });
    if (data is! Map || record.id.isEmpty || record.isWarranty != warranty ||
        record.isPurchaseReturn) {
      throw const SalesInvoiceApiException(
        statusCode: 502,
        message: 'Cliks returned an incomplete or unexpected return record. Check the returns list before retrying.',
      );
    }
    return record;
  }

  /// `POST /compliance/einvoice/generate`
  Future<EInvoiceRecordModel> generateEInvoice({
    required SalesInvoiceModel invoice,
    String? accountEmail,
    String? branchId,
  }) async {
    final parsedInv = int.tryParse(invoice.id);
    final data = await _api.post(
      '/compliance/einvoice/generate',
      accountEmail: accountEmail,
      branchId: branchId,
      body: {'invoice_id': parsedInv ?? invoice.id},
    );
    final map = data is Map ? Map<String, dynamic>.from(data) : const <String, dynamic>{};
    return EInvoiceRecordModel.fromGenerationJson(map, sourceInvoice: invoice);
  }

  /// `POST /compliance/eway-bill/generate`
  Future<EWayBillRecordModel> generateEWayBill({
    required SalesInvoiceModel invoice,
    required String transporterId,
    required String carrierName,
    required String vehicleNo,
    required double distanceKm,
    required String transportMode,
    required String routeLabel,
    String? accountEmail,
    String? branchId,
  }) async {
    final parsedInv = int.tryParse(invoice.id);
    final data = await _api.post(
      '/compliance/eway-bill/generate',
      accountEmail: accountEmail,
      branchId: branchId,
      body: {
        if (invoice.id.isNotEmpty) 'invoice_id': parsedInv ?? invoice.id,
        if (invoice.invoiceNumber.isNotEmpty)
          'invoice_number': invoice.invoiceNumber,
        'transporter_id': transporterId,
        if (carrierName.isNotEmpty) 'carrier_name': carrierName,
        'vehicle_no': vehicleNo,
        'distance_km': distanceKm.round(),
        'transport_mode': transportMode,
      },
    );
    final map = data is Map ? Map<String, dynamic>.from(data) : const <String, dynamic>{};
    return EWayBillRecordModel.fromGenerationJson(
      map,
      sourceInvoice: invoice,
      carrierName: carrierName,
      transporterId: transporterId,
      vehicleNo: vehicleNo,
      distanceKm: distanceKm,
      transportMode: transportMode,
      routeLabel: routeLabel,
    );
  }

  Future<List<DeliveryDriver>> fetchDeliveryDrivers({
    required String accountEmail,
    required String branchId,
  }) async {
    final response = await _api.getRaw(
      '/compliance/drivers',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final data = response is Map ? response['data'] : response;
    final drivers = data is Map
        ? data['drivers']
        : response is Map
        ? response['drivers']
        : null;
    final rows = data is List && (data.isNotEmpty || drivers is! List)
        ? data
        : drivers;
    if (rows is! List || rows.any((row) => row is! Map<String, dynamic>)) {
      throw const SalesInvoiceApiException(
        statusCode: 502,
        message: 'Cliks returned an invalid driver list.',
      );
    }
    return rows
        .cast<Map<String, dynamic>>()
        .map(DeliveryDriver.fromJson)
        .toList();
  }

  Future<void> registerDeliveryDriver(
    DeliveryDriver driver, {
    required String accountEmail,
    required String branchId,
  }) async {
    await _api.post(
      '/compliance/drivers',
      accountEmail: accountEmail,
      branchId: branchId,
      body: driver.toApiJson(),
    );
  }

  /// `GET /compliance/challans`
  Future<List<DeliveryChallanModel>> fetchDeliveryChallans({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/compliance/challans',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractInvoiceJsonList(data)
        .map((e) => DeliveryChallanModel.fromJson(e))
        .toList();
  }

  /// `POST /compliance/challans/:id/confirm`
  Future<DeliveryChallanModel> confirmDeliveryChallan({
    required String challanId,
    required String otpCode,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/compliance/challans/$challanId/confirm',
      accountEmail: accountEmail,
      branchId: branchId,
      body: {
        'otp_code': otpCode,
        'otp': otpCode,
      },
    );
    final map = data is Map
        ? Map<String, dynamic>.from(data)
        : const <String, dynamic>{};
    return DeliveryChallanModel.fromJson(map);
  }

  /// `POST /compliance/challans` (falls back to `POST /compliance/delivery-challans` on 404)
  Future<DeliveryChallanModel> createDeliveryChallan({
    required String challanNo,
    required String customerId,
    required String customerName,
    String? invoiceNumber,
    required String challanDate,
    required String vehicleNo,
    required List<Map<String, dynamic>> items,
    String? accountEmail,
    String? branchId,
  }) async {
    final parsedCust = int.tryParse(customerId);
    final body = <String, dynamic>{
      'challan_number': challanNo,
      'challan_no': challanNo,
      'customer_name': customerName,
      if (customerId.isNotEmpty) 'customer_id': parsedCust ?? customerId,
      if (invoiceNumber != null && invoiceNumber.isNotEmpty)
        'linked_invoice_id': invoiceNumber,
      'challan_date': challanDate,
      'vehicle_number': vehicleNo,
      'vehicle_no': vehicleNo,
      'items': items,
    };

    dynamic data;
    try {
      data = await _api.post(
        '/compliance/challans',
        accountEmail: accountEmail,
        branchId: branchId,
        body: body,
      );
    } on SalesInvoiceApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      data = await _api.post(
        '/compliance/delivery-challans',
        accountEmail: accountEmail,
        branchId: branchId,
        body: body,
      );
    }
    final map = data is Map ? Map<String, dynamic>.from(data) : const <String, dynamic>{};
    return DeliveryChallanModel.fromJson(
      map,
      fallbackCustomer: customerName,
      fallbackInvoiceNo: invoiceNumber,
      fallbackDate: challanDate,
      fallbackVehicle: vehicleNo,
    );
  }

  /// Read-only customer dropdown source: `GET /customers`
  Future<List<SalesInvoiceCustomerModel>> fetchCustomers({
    String? accountEmail,
    String? branchId,
  }) async {
    final cleanBranch = SalesInvoiceApiService.sanitizeBranchId(branchId);
    final data = await _api.get(
      '/customers',
      accountEmail: accountEmail,
      branchId: branchId,
      queryParams: {
        'page': '1',
        'limit': '200',
        'branch_id': ?cleanBranch,
      },
    );
    return extractInvoiceJsonList(data)
        .map(SalesInvoiceCustomerModel.fromJson)
        .toList();
  }

  /// Read-only product catalog source: `GET /products` (paginated across all
  /// pages for the active account/branch) with `GET /inventory` fallback on 404.
  Future<List<SalesInvoiceProductModel>> fetchProducts({
    String? accountEmail,
    String? branchId,
    int limit = 100,
    int maxPages = 20,
  }) async {
    final cleanBranch = SalesInvoiceApiService.sanitizeBranchId(branchId);
    try {
      final all = <SalesInvoiceProductModel>[];
      final seenIds = <String>{};
      var page = 1;

      while (page <= maxPages) {
        final raw = await _api.getRaw(
          '/products',
          accountEmail: accountEmail,
          branchId: branchId,
          queryParams: {
            'page': page.toString(),
            'limit': limit.toString(),
            'branch_id': ?cleanBranch,
          },
        );
        final pageItems = extractInvoiceJsonList(raw)
            .map(SalesInvoiceProductModel.fromJson)
            .toList();
        if (pageItems.isEmpty) break;

        var addedAny = false;
        for (final item in pageItems) {
          final key = item.id.isNotEmpty
              ? item.id
              : '${item.name}:${item.sku}:${all.length}';
          if (seenIds.add(key)) {
            all.add(item);
            addedAny = true;
          }
        }
        if (!addedAny || pageItems.length < limit) break;

        int? explicitTotal;
        if (raw is Map) {
          final meta = raw['meta'] ?? raw['pagination'];
          final rawTotal = (meta is Map ? (meta['total'] ?? meta['totalCount']) : null) ??
              raw['total'] ??
              raw['count'];
          if (rawTotal is num) {
            explicitTotal = rawTotal.toInt();
          } else if (rawTotal != null) {
            explicitTotal = int.tryParse(rawTotal.toString());
          }
        }
        if (explicitTotal != null && all.length >= explicitTotal) break;
        page++;
      }
      return all;
    } on SalesInvoiceApiException catch (e) {
      if (!e.isNotFound) rethrow;
      final invData = await _api.get(
        '/inventory',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return extractInvoiceJsonList(invData)
          .map(SalesInvoiceProductModel.fromJson)
          .toList();
    }
  }

  /// Read-only business profile: `GET /profile`
  Future<BusinessProfileSummary?> fetchBusinessProfile({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/profile',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map) {
      return BusinessProfileSummary.fromJson(Map<String, dynamic>.from(data));
    }
    return null;
  }

  /// Active invoice template setting via `GET /settings`
  Future<String?> fetchActiveInvoiceTemplate({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/settings',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map) {
      final raw = data['invoice_template'] ??
          data['active_template'] ??
          data['invoiceTemplate'] ??
          data['template_id'];
      final trimmed = raw?.toString().trim() ?? '';
      if (trimmed.isNotEmpty && trimmed.toLowerCase() != 'null') {
        return trimmed;
      }
    }
    return null;
  }

  /// Persist active invoice template via `PUT /settings`
  Future<void> saveActiveInvoiceTemplate({
    required String templateId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.put(
      '/settings',
      accountEmail: accountEmail,
      branchId: branchId,
      body: {'invoice_template': templateId},
    );
  }

  /// Fetch user/branch invoice settings via `GET /settings`
  Future<Map<String, dynamic>?> fetchInvoiceSettings({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/settings',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return null;
  }

  /// Persist user/branch invoice settings via `PATCH /settings`
  Future<void> saveInvoiceSettings({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.patch(
      '/settings',
      accountEmail: accountEmail,
      branchId: branchId,
      body: payload,
    );
  }
}

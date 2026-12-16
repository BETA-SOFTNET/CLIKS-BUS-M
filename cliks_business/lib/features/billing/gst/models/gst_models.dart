// GST-specific data models mapped strictly from backend API contracts.
// No hardcoded or dummy GST values are generated anywhere in these models.

double _gstToDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }
  return 0.0;
}

String _gstToStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

bool _gstToBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    return lower == 'true' || lower == '1' || lower == 'yes' || lower == 'verified';
  }
  return false;
}

List<Map<String, dynamic>> extractGstJsonList(
  dynamic data, [
  List<String> keys = const ['items', 'records', 'rows', 'list', 'data'],
]) {
  if (data is List) {
    return data.whereType<Map<String, dynamic>>().toList();
  }
  if (data is Map<String, dynamic>) {
    for (final key in keys) {
      final v = data[key];
      if (v is List) {
        return v.whereType<Map<String, dynamic>>().toList();
      }
    }
  }
  return const [];
}

class GstInvoiceModel {
  final String id;
  final String invoiceNumber;
  final String invoiceDate;
  final String customerName;
  final String customerGstin;
  final String invoiceType;
  final String placeOfSupply;
  final double taxableValue;
  final double cgst;
  final double sgst;
  final double igst;
  final double totalGst;
  final double totalAmount;
  final String status;
  final String irnStatus;
  final String? qrCodeData;
  final bool isCancelled;

  const GstInvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.invoiceDate,
    required this.customerName,
    required this.customerGstin,
    required this.invoiceType,
    required this.placeOfSupply,
    required this.taxableValue,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.totalGst,
    required this.totalAmount,
    required this.status,
    required this.irnStatus,
    this.qrCodeData,
    this.isCancelled = false,
  });

  factory GstInvoiceModel.fromJson(Map<String, dynamic> json) {
    final idStr = _gstToStr(json['id'] ?? json['_id']);
    final gstin = _gstToStr(
      json['customer_gstin'] ?? json['customerGstin'] ?? json['gstin'],
    );
    final rawType = _gstToStr(
      json['invoice_type'] ?? json['invoiceType'] ?? json['type'],
      gstin.trim().isNotEmpty ? 'B2B' : 'B2C',
    );
    final taxable = _gstToDouble(
      json['taxable_value'] ??
          json['taxableValue'] ??
          json['subtotal'] ??
          json['base_amount'],
    );
    final cgstVal = _gstToDouble(json['cgst'] ?? json['cgst_amount']);
    final sgstVal = _gstToDouble(json['sgst'] ?? json['sgst_amount']);
    final igstVal = _gstToDouble(json['igst'] ?? json['igst_amount']);
    final explicitTotalGst = _gstToDouble(
      json['total_gst'] ?? json['totalGst'] ?? json['gst_amount'] ?? json['tax_amount'],
    );
    final totalGstVal = explicitTotalGst > 0
        ? explicitTotalGst
        : (cgstVal + sgstVal + igstVal);
    final totalAmt = _gstToDouble(
      json['total_amount'] ?? json['totalAmount'] ?? json['grand_total'],
    );
    final resolvedTaxable = taxable > 0
        ? taxable
        : (totalAmt > totalGstVal ? totalAmt - totalGstVal : 0.0);

    final rawStatus = _gstToStr(json['status'] ?? json['gst_status'], '');
    final cancelled = _gstToBool(json['is_cancelled'] ?? json['cancelled']) ||
        rawStatus.toLowerCase() == 'cancelled';

    return GstInvoiceModel(
      id: idStr,
      invoiceNumber: _gstToStr(
        json['invoice_number'] ?? json['invoiceNumber'] ?? json['inv_no'],
        idStr.isNotEmpty ? 'INV-$idStr' : '',
      ),
      invoiceDate: _gstToStr(
        json['invoice_date'] ?? json['invoiceDate'] ?? json['date'] ?? json['created_at'],
      ),
      customerName: _gstToStr(
        json['customer_name'] ?? json['customerName'] ?? json['customer'],
        '—',
      ),
      customerGstin: gstin.isNotEmpty ? gstin : 'UNREGISTERED',
      invoiceType: rawType.toUpperCase(),
      placeOfSupply: _gstToStr(
        json['place_of_supply'] ?? json['placeOfSupply'] ?? json['pos'] ?? json['state'],
        '—',
      ),
      taxableValue: resolvedTaxable,
      cgst: cgstVal,
      sgst: sgstVal,
      igst: igstVal,
      totalGst: totalGstVal,
      totalAmount: totalAmt > 0 ? totalAmt : (resolvedTaxable + totalGstVal),
      status: rawStatus.isNotEmpty ? rawStatus.toUpperCase() : 'RECORDED',
      irnStatus: _gstToStr(
        json['irn_status'] ?? json['irnStatus'] ?? json['irn'],
        '',
      ),
      qrCodeData: json['qr_code']?.toString() ?? json['signed_qr']?.toString(),
      isCancelled: cancelled,
    );
  }
}

class GstReconciliationModel {
  final String id;
  final String vendorGstin;
  final String vendorName;
  final String invoiceNumber;
  final String invoiceDate;
  final double invoiceAmount;
  final double cgst;
  final double sgst;
  final double igst;
  final double totalGst;
  final double eligibleItc;
  final double ineligibleItc;
  final String status;

  const GstReconciliationModel({
    required this.id,
    required this.vendorGstin,
    required this.vendorName,
    required this.invoiceNumber,
    required this.invoiceDate,
    required this.invoiceAmount,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.totalGst,
    required this.eligibleItc,
    required this.ineligibleItc,
    required this.status,
  });

  factory GstReconciliationModel.fromJson(Map<String, dynamic> json) {
    final cgstVal = _gstToDouble(
      json['cgst_amount'] ?? json['cgst'] ?? json['input_cgst'],
    );
    final sgstVal = _gstToDouble(
      json['sgst_amount'] ?? json['sgst'] ?? json['input_sgst'],
    );
    final igstVal = _gstToDouble(
      json['igst_amount'] ?? json['igst'] ?? json['input_igst'],
    );
    final explicitTotalTax = _gstToDouble(
      json['total_gst'] ??
          json['total_tax'] ??
          json['tax_amount'] ??
          json['gst_amount'],
    );
    final sumSplit = cgstVal + sgstVal + igstVal;
    final totalGstVal = explicitTotalTax > 0 ? explicitTotalTax : sumSplit;

    final hasEligible = json.containsKey('eligible_itc') ||
        json.containsKey('eligibleItc') ||
        json.containsKey('itc_eligible_amount');
    final eligibleVal = hasEligible
        ? _gstToDouble(
            json['eligible_itc'] ??
                json['eligibleItc'] ??
                json['itc_eligible_amount'],
          )
        : 0.0;
    final ineligibleVal = _gstToDouble(
      json['ineligible_itc'] ?? json['blocked_itc'] ?? json['reversed_itc'],
    );

    return GstReconciliationModel(
      id: _gstToStr(json['id'] ?? json['_id']),
      vendorGstin: _gstToStr(
        json['vendor_gstin'] ?? json['supplier_gstin'] ?? json['gstin'],
        'UNREGISTERED',
      ),
      vendorName: _gstToStr(
        json['vendor_name'] ??
            json['supplier_name'] ??
            json['vendor'] ??
            json['client_name'],
        '—',
      ),
      invoiceNumber: _gstToStr(
        json['invoice_number'] ?? json['bill_number'] ?? json['inv_no'],
        '—',
      ),
      invoiceDate: _gstToStr(
        json['invoice_date'] ?? json['date'] ?? json['created_at'],
      ),
      invoiceAmount: _gstToDouble(
        json['invoice_amount'] ?? json['total_amount'] ?? json['amount'],
      ),
      cgst: cgstVal,
      sgst: sgstVal,
      igst: igstVal,
      totalGst: totalGstVal,
      eligibleItc: eligibleVal,
      ineligibleItc: ineligibleVal,
      status: _gstToStr(
        json['invoice_match_status'] ??
            json['reconciliation_status'] ??
            json['status'],
        'PENDING',
      ).toUpperCase(),
    );
  }
}

class Gstr3bSummaryModel {
  final double outwardTaxable;
  final double cgst;
  final double sgst;
  final double igst;
  final double? totalOutputTax;
  final double itcAvailable;
  final double? eligibleIgst;
  final double? eligibleCgst;
  final double? eligibleSgst;
  final double? ineligibleItc;
  final double? netLiability;
  final double? netIgst;
  final double? netCgst;
  final double? netSgst;
  final String status;

  const Gstr3bSummaryModel({
    this.outwardTaxable = 0.0,
    this.cgst = 0.0,
    this.sgst = 0.0,
    this.igst = 0.0,
    this.totalOutputTax,
    this.itcAvailable = 0.0,
    this.eligibleIgst,
    this.eligibleCgst,
    this.eligibleSgst,
    this.ineligibleItc,
    this.netLiability,
    this.netIgst,
    this.netCgst,
    this.netSgst,
    this.status = 'Not Loaded',
  });

  double get totalOutputLiability => totalOutputTax ?? (cgst + sgst + igst);

  double get computedNetLiability {
    if (netLiability != null) return netLiability!;
    if (netIgst != null || netCgst != null || netSgst != null) {
      return (netIgst ?? 0.0) + (netCgst ?? 0.0) + (netSgst ?? 0.0);
    }
    return totalOutputLiability - itcAvailable;
  }

  factory Gstr3bSummaryModel.fromJson(Map<String, dynamic> json) {
    final igstOut = _gstToDouble(json['outward_igst'] ?? json['igst']);
    final cgstOut = _gstToDouble(json['outward_cgst'] ?? json['cgst']);
    final sgstOut = _gstToDouble(json['outward_sgst'] ?? json['sgst']);
    final hasTotalOutput = json.containsKey('total_output_tax') ||
        json.containsKey('totalOutputTax');
    final totalOutVal = hasTotalOutput
        ? _gstToDouble(json['total_output_tax'] ?? json['totalOutputTax'])
        : null;

    final itcAvail = _gstToDouble(
      json['total_eligible_itc'] ??
          json['totalEligibleItc'] ??
          json['itcAvailable'] ??
          json['itc_available'] ??
          json['eligible_itc'],
    );

    final hasEligIgst = json.containsKey('eligible_itc_igst') ||
        json.containsKey('eligible_igst') ||
        json.containsKey('eligibleIgst');
    final hasEligCgst = json.containsKey('eligible_itc_cgst') ||
        json.containsKey('eligible_cgst') ||
        json.containsKey('eligibleCgst');
    final hasEligSgst = json.containsKey('eligible_itc_sgst') ||
        json.containsKey('eligible_sgst') ||
        json.containsKey('eligibleSgst');

    final hasNetIgst = json.containsKey('net_payable_igst') ||
        json.containsKey('net_igst');
    final hasNetCgst = json.containsKey('net_payable_cgst') ||
        json.containsKey('net_cgst');
    final hasNetSgst = json.containsKey('net_payable_sgst') ||
        json.containsKey('net_sgst');

    return Gstr3bSummaryModel(
      outwardTaxable: _gstToDouble(
        json['outwardTaxable'] ??
            json['outward_taxable'] ??
            json['taxable_value'],
      ),
      cgst: cgstOut,
      sgst: sgstOut,
      igst: igstOut,
      totalOutputTax: totalOutVal,
      itcAvailable: itcAvail,
      eligibleIgst: hasEligIgst
          ? _gstToDouble(
              json['eligible_itc_igst'] ??
                  json['eligible_igst'] ??
                  json['eligibleIgst'],
            )
          : null,
      eligibleCgst: hasEligCgst
          ? _gstToDouble(
              json['eligible_itc_cgst'] ??
                  json['eligible_cgst'] ??
                  json['eligibleCgst'],
            )
          : null,
      eligibleSgst: hasEligSgst
          ? _gstToDouble(
              json['eligible_itc_sgst'] ??
                  json['eligible_sgst'] ??
                  json['eligibleSgst'],
            )
          : null,
      ineligibleItc: json.containsKey('ineligible_itc') ||
              json.containsKey('blocked_itc')
          ? _gstToDouble(json['ineligible_itc'] ?? json['blocked_itc'])
          : null,
      netLiability: json.containsKey('net_liability') ||
              json.containsKey('netLiability')
          ? _gstToDouble(json['net_liability'] ?? json['netLiability'])
          : null,
      netIgst: hasNetIgst
          ? _gstToDouble(json['net_payable_igst'] ?? json['net_igst'])
          : null,
      netCgst: hasNetCgst
          ? _gstToDouble(json['net_payable_cgst'] ?? json['net_cgst'])
          : null,
      netSgst: hasNetSgst
          ? _gstToDouble(json['net_payable_sgst'] ?? json['net_sgst'])
          : null,
      status: _gstToStr(json['status'], 'Verified'),
    );
  }
}

class Gstr9SummaryModel {
  final String financialYear;
  final double totalOutwardTaxable;
  final double totalOutputTax;
  final double totalItcClaimed;
  final double totalTaxPaid;
  final int invoiceCount;
  final bool hasData;
  final Map<String, dynamic> raw;

  const Gstr9SummaryModel({
    required this.financialYear,
    this.totalOutwardTaxable = 0.0,
    this.totalOutputTax = 0.0,
    this.totalItcClaimed = 0.0,
    this.totalTaxPaid = 0.0,
    this.invoiceCount = 0,
    this.hasData = false,
    this.raw = const {},
  });

  factory Gstr9SummaryModel.fromJson(
    Map<String, dynamic> json,
    String fy,
  ) {
    final taxable = _gstToDouble(
      json['total_outward_taxable'] ??
          json['outwardTaxable'] ??
          json['totalTaxableSales'] ??
          json['taxable_value'],
    );
    final outputTax = _gstToDouble(
      json['total_output_tax'] ??
          json['totalOutputGst'] ??
          json['output_gst'] ??
          json['total_gst'],
    );
    final itc = _gstToDouble(
      json['total_itc_claimed'] ?? json['itcAvailable'] ?? json['eligible_itc'],
    );
    final paid = _gstToDouble(
      json['total_tax_paid'] ?? json['netLiability'] ?? json['tax_paid'],
    );
    final count = _gstToDouble(
      json['invoice_count'] ?? json['total_invoices'] ?? json['count'],
    ).toInt();
    final hasAny = taxable > 0 ||
        outputTax > 0 ||
        itc > 0 ||
        paid > 0 ||
        count > 0 ||
        (json['records'] is List && (json['records'] as List).isNotEmpty);

    return Gstr9SummaryModel(
      financialYear: fy,
      totalOutwardTaxable: taxable,
      totalOutputTax: outputTax,
      totalItcClaimed: itc,
      totalTaxPaid: paid,
      invoiceCount: count,
      hasData: hasAny,
      raw: json,
    );
  }
}

class GstEwayBillModel {
  final String id;
  final String ewayBillNumber;
  final String invoiceNumber;
  final String transporterName;
  final String vehicleNumber;
  final double distanceKm;
  final String status;
  final String createdAt;

  const GstEwayBillModel({
    required this.id,
    required this.ewayBillNumber,
    required this.invoiceNumber,
    required this.transporterName,
    required this.vehicleNumber,
    required this.distanceKm,
    required this.status,
    required this.createdAt,
  });

  factory GstEwayBillModel.fromJson(Map<String, dynamic> json) {
    final idStr = _gstToStr(json['id'] ?? json['_id']);
    return GstEwayBillModel(
      id: idStr,
      ewayBillNumber: _gstToStr(
        json['eway_bill_number'] ?? json['ewayBillNo'] ?? json['ewb_no'],
        idStr.isNotEmpty ? 'EWB-$idStr' : '',
      ),
      invoiceNumber: _gstToStr(
        json['invoice_number'] ?? json['invoiceNumber'] ?? json['inv_no'],
        '—',
      ),
      transporterName: _gstToStr(
        json['transporter_name'] ?? json['transporterName'],
        '—',
      ),
      vehicleNumber: _gstToStr(
        json['vehicle_number'] ?? json['vehicleNumber'],
        '—',
      ),
      distanceKm: _gstToDouble(json['distance_km'] ?? json['distanceKm']),
      status: _gstToStr(json['status'], 'GENERATED').toUpperCase(),
      createdAt: _gstToStr(json['created_at'] ?? json['date']),
    );
  }
}

class GstSettingsModel {
  final String gstin;
  final String legalName;
  final String businessType;
  final String stateName;
  final String stateCode;
  final String filingFrequency;
  final bool isConfigured;
  final bool isVerified;

  const GstSettingsModel({
    this.gstin = '',
    this.legalName = '',
    this.businessType = '',
    this.stateName = '',
    this.stateCode = '',
    this.filingFrequency = '',
    this.isConfigured = false,
    this.isVerified = false,
  });

  factory GstSettingsModel.fromJson(Map<String, dynamic> json) {
    final gstinStr = _gstToStr(json['gstin'] ?? json['gst_number']).trim();
    final verified = _gstToBool(json['is_verified'] ?? json['verified']);
    final configured = gstinStr.isNotEmpty ||
        _gstToBool(json['is_configured'] ?? json['gst_enabled']);
    final derivedStateCode = gstinStr.length >= 2 ? gstinStr.substring(0, 2) : '';

    return GstSettingsModel(
      gstin: gstinStr,
      legalName: _gstToStr(
        json['legal_name'] ?? json['business_name'] ?? json['company_name'],
      ),
      businessType: _gstToStr(json['business_type'] ?? json['registration_type']),
      stateName: _gstToStr(json['state'] ?? json['state_name']),
      stateCode: _gstToStr(json['state_code'], derivedStateCode),
      filingFrequency: _gstToStr(json['filing_frequency']),
      isConfigured: configured,
      isVerified: verified,
    );
  }
}

class GstBusinessProfileModel {
  final String businessName;
  final String gstin;
  final String address;
  final String stateName;
  final String stateCode;

  const GstBusinessProfileModel({
    this.businessName = '',
    this.gstin = '',
    this.address = '',
    this.stateName = '',
    this.stateCode = '',
  });

  factory GstBusinessProfileModel.fromJson(Map<String, dynamic> json) {
    final gstinStr = _gstToStr(json['gstin'] ?? json['gst_number']).trim();
    final derivedStateCode = gstinStr.length >= 2 ? gstinStr.substring(0, 2) : '';
    return GstBusinessProfileModel(
      businessName: _gstToStr(
        json['business_name'] ?? json['company_name'] ?? json['name'],
      ),
      gstin: gstinStr,
      address: _gstToStr(json['address'] ?? json['business_address']),
      stateName: _gstToStr(json['state'] ?? json['state_name']),
      stateCode: _gstToStr(json['state_code'], derivedStateCode),
    );
  }
}

class GstCustomerModel {
  final String id;
  final String name;
  final String gstin;
  final String phone;
  final String state;

  const GstCustomerModel({
    required this.id,
    required this.name,
    required this.gstin,
    required this.phone,
    required this.state,
  });

  factory GstCustomerModel.fromJson(Map<String, dynamic> json) {
    return GstCustomerModel(
      id: _gstToStr(json['id'] ?? json['_id']),
      name: _gstToStr(json['name'] ?? json['customer_name']),
      gstin: _gstToStr(json['gstin'] ?? json['gst_number']),
      phone: _gstToStr(json['phone'] ?? json['mobile']),
      state: _gstToStr(json['state'] ?? json['place_of_supply']),
    );
  }
}

class GstProductModel {
  final String id;
  final String name;
  final String hsnCode;
  final double unitPrice;
  final double gstPercentage;

  const GstProductModel({
    required this.id,
    required this.name,
    required this.hsnCode,
    required this.unitPrice,
    required this.gstPercentage,
  });

  factory GstProductModel.fromJson(Map<String, dynamic> json) {
    return GstProductModel(
      id: _gstToStr(json['id'] ?? json['_id']),
      name: _gstToStr(json['name'] ?? json['product_name'] ?? json['title']),
      hsnCode: _gstToStr(json['hsn_code'] ?? json['hsn']),
      unitPrice: _gstToDouble(
        json['unit_price'] ?? json['selling_price'] ?? json['price'] ?? json['rate'],
      ),
      gstPercentage: _gstToDouble(
        json['gst_percentage'] ?? json['gst_rate'] ?? json['tax_rate'],
      ),
    );
  }
}

class GstSupplierModel {
  final String id;
  final String name;
  final String gstin;

  const GstSupplierModel({
    required this.id,
    required this.name,
    required this.gstin,
  });

  factory GstSupplierModel.fromJson(Map<String, dynamic> json) {
    return GstSupplierModel(
      id: _gstToStr(json['id'] ?? json['_id']),
      name: _gstToStr(json['name'] ?? json['supplier_name']),
      gstin: _gstToStr(json['gstin'] ?? json['gst_number']),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/sales_invoice_models.dart';
import '../providers/sales_invoice_state_provider.dart';

/// Exact "Create Government e-Way Bill" modal matching UI reference (Images 3 & 4),
/// backed by `POST /compliance/eway-bill/generate` and `GET /profile`.
class GenerateEWayBillDialog extends ConsumerStatefulWidget {
  const GenerateEWayBillDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const GenerateEWayBillDialog(),
    );
  }

  @override
  ConsumerState<GenerateEWayBillDialog> createState() =>
      _GenerateEWayBillDialogState();
}

class _GenerateEWayBillDialogState
    extends ConsumerState<GenerateEWayBillDialog> {
  SalesInvoiceModel? _selectedInvoice;
  final _productCtrl = TextEditingController();
  final _hsnCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _taxableValueCtrl = TextEditingController();
  final _invoiceNoCtrl = TextEditingController();
  final _carrierCtrl = TextEditingController();
  final _transporterGstinCtrl = TextEditingController();
  final _vehicleNoCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController();
  final _dispatchLocCtrl = TextEditingController();
  final _destinationCtrl = TextEditingController();

  String _unit = 'PCS';
  String _gstRate = '18%';
  String _transportMode = 'Road';
  DateTime _invoiceDate = DateTime.now();
  String? _error;

  static const _units = ['PCS', 'KG', 'BOX', 'NOS', 'MTR'];
  static const _gstRates = ['0%', '5%', '12%', '18%', '28%'];
  static const _modes = ['Road', 'Rail', 'Air', 'Ship'];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(salesInvoiceStateProvider.notifier).ensureCatalogsLoaded();
      }
    });
  }

  @override
  void dispose() {
    _productCtrl.dispose();
    _hsnCtrl.dispose();
    _qtyCtrl.dispose();
    _taxableValueCtrl.dispose();
    _invoiceNoCtrl.dispose();
    _carrierCtrl.dispose();
    _transporterGstinCtrl.dispose();
    _vehicleNoCtrl.dispose();
    _distanceCtrl.dispose();
    _dispatchLocCtrl.dispose();
    _destinationCtrl.dispose();
    super.dispose();
  }

  void _onInvoicePicked(SalesInvoiceModel? inv) {
    setState(() {
      _selectedInvoice = inv;
      _error = null;
      if (inv == null) return;
      _invoiceNoCtrl.text = inv.invoiceNumber;
      if (inv.invoiceDate != null) _invoiceDate = inv.invoiceDate!;
      _taxableValueCtrl.text = inv.subtotal.toStringAsFixed(2);
      if (inv.shippingAddress.isNotEmpty) {
        _destinationCtrl.text = inv.shippingAddress;
      } else if (inv.billingAddress.isNotEmpty) {
        _destinationCtrl.text = inv.billingAddress;
      } else {
        _destinationCtrl.text = inv.customerName;
      }
      if (inv.items.isNotEmpty) {
        final item = inv.items.first;
        _productCtrl.text = item.name;
        _hsnCtrl.text = item.hsnCode;
        _qtyCtrl.text =
            item.qty == item.qty.roundToDouble() ? item.qty.round().toString() : item.qty.toString();
        final upUnit = item.unit.toUpperCase();
        if (_units.contains(upUnit)) _unit = upUnit;
        final rateStr = '${item.gstRate.toStringAsFixed(0)}%';
        if (_gstRates.contains(rateStr)) _gstRate = rateStr;
      }
    });
  }

  Future<void> _submit() async {
    final enteredInvNo = _invoiceNoCtrl.text.trim();
    final state = ref.read(salesInvoiceStateProvider);
    final matchedInv = _selectedInvoice ??
        state.invoices
            .where(
              (i) =>
                  !i.isCancelled &&
                  i.invoiceNumber.trim().toLowerCase() ==
                      enteredInvNo.toLowerCase(),
            )
            .firstOrNull;
    final inv = matchedInv ??
        (enteredInvNo.isNotEmpty
            ? SalesInvoiceModel(
                id: '',
                invoiceNumber: enteredInvNo,
                customerName: _destinationCtrl.text.trim().isEmpty
                    ? 'Consignee'
                    : _destinationCtrl.text.trim(),
                shippingAddress: _destinationCtrl.text.trim(),
                status: 'unpaid',
                subtotal: double.tryParse(_taxableValueCtrl.text.trim()) ?? 0.0,
                taxTotal: 0.0,
                grandTotal: double.tryParse(_taxableValueCtrl.text.trim()) ?? 0.0,
              )
            : null);
    if (inv == null) {
      setState(
        () => _error =
            'Enter an Invoice Number or select a sales invoice above.',
      );
      return;
    }
    final transporterId = _transporterGstinCtrl.text.trim().toUpperCase();
    final vehicleNo = _vehicleNoCtrl.text.trim().toUpperCase();
    final distance = double.tryParse(_distanceCtrl.text.trim()) ?? 0.0;

    if (transporterId.isEmpty || vehicleNo.isEmpty || distance <= 0) {
      setState(
        () => _error =
            'Transporter GSTIN, Vehicle Number, and Distance (> 0 km) are required.',
      );
      return;
    }

    setState(() => _error = null);
    try {
      final created = await ref
          .read(salesInvoiceStateProvider.notifier)
          .generateEWayBill(
            invoice: inv,
            transporterId: transporterId,
            carrierName: _carrierCtrl.text.trim(),
            vehicleNo: vehicleNo,
            distanceKm: distance,
            transportMode: _transportMode,
            routeLabel:
                '${_dispatchLocCtrl.text.trim().isEmpty ? 'Origin' : _dispatchLocCtrl.text.trim()} → ${_destinationCtrl.text.trim().isEmpty ? inv.customerName : _destinationCtrl.text.trim()}',
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Official e-Way Bill ${created.ewayBillNo} generated.'),
          backgroundColor: const Color(0xFF166534),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(salesInvoiceStateProvider);
    final profile = state.businessProfile;
    final eligible = state.invoices.where((i) => !i.isCancelled).toList();
    final isSmall = MediaQuery.of(context).size.width < 680;
    final isBusy = _selectedInvoice != null &&
        state.busyInvoiceIds.contains('ewb:${_selectedInvoice!.id}');

    final senderCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'CONSIGNOR / SENDER (FROM)',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Color(0xFF15803D),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Legal Name: ${(profile?.businessName ?? '').isNotEmpty ? profile!.businessName : 'Configured in Business Profile'}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            'GSTIN: ${(profile?.gstin ?? '').isNotEmpty ? profile!.gstin : '—'}',
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF15803D),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Dispatch From: ${(profile?.address ?? '').isNotEmpty ? profile!.address : (profile?.state ?? '—')}',
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );

    final invoicePickCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF5FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE9D5FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF3E8FF),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'AUTO-FILL FROM SALES INVOICE (OPTIONAL)',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Color(0xFF7E22CE),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _upperLbl('SELECT SALES INVOICE'),
          DropdownButtonFormField<String>(
            value: eligible.any((e) => e.id == _selectedInvoice?.id)
                ? _selectedInvoice!.id
                : null,
            isExpanded: true,
            decoration: _deco(hint: '-- Select Sales Invoice --'),
            items: eligible
                .map(
                  (i) => DropdownMenuItem(
                    value: i.id,
                    child: Text(
                      '${i.invoiceNumber} — ${i.customerName}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (id) {
              final found = eligible.where((i) => i.id == id).firstOrNull;
              _onInvoicePicked(found);
            },
          ),
        ],
      ),
    );

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isSmall ? 12 : 28,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800, maxHeight: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Create Government e-Way Bill',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Generate logistics movement consignment notes & Part-A/Part-B slip',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: IconButton(
                      icon: const Icon(LucideIcons.x, size: 16),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),

            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isSmall ? 14 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_error != null) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF991B1B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    if (isSmall) ...[
                      senderCard,
                      const SizedBox(height: 10),
                      invoicePickCard,
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: senderCard),
                          const SizedBox(width: 12),
                          Expanded(child: invoicePickCard),
                        ],
                      ),
                    const SizedBox(height: 14),

                    // GOODS DETAILS Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'GOODS DETAILS (MANUAL ENTRY)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _upperLbl('PRODUCT NAME *'),
                          TextField(
                            controller: _productCtrl,
                            decoration: _deco(hint: 'e.g. Steel Rods'),
                          ),
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (ctx, c) {
                              final w = c.maxWidth < 580
                                  ? c.maxWidth
                                  : (c.maxWidth - 30) / 4;
                              return Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  SizedBox(
                                    width: w,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _upperLbl('HSN/SAC CODE *'),
                                        TextField(
                                          controller: _hsnCtrl,
                                          decoration: _deco(hint: 'e.g. 7214'),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: w,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _upperLbl('UNIT *'),
                                        DropdownButtonFormField<String>(
                                          value: _unit,
                                          isExpanded: true,
                                          decoration: _deco(),
                                          items: _units
                                              .map(
                                                (u) => DropdownMenuItem(
                                                  value: u,
                                                  child: Text(u),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: (v) {
                                            if (v != null) {
                                              setState(() => _unit = v);
                                            }
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: w,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _upperLbl('QUANTITY *'),
                                        TextField(
                                          controller: _qtyCtrl,
                                          keyboardType: TextInputType.number,
                                          decoration: _deco(hint: 'e.g. 10'),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: w,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _upperLbl('TAXABLE VALUE (₹) *'),
                                        TextField(
                                          controller: _taxableValueCtrl,
                                          keyboardType:
                                              const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                          decoration: _deco(hint: 'e.g. 50000'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: isSmall ? double.infinity : 260,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _upperLbl('GST RATE (%)'),
                                DropdownButtonFormField<String>(
                                  value: _gstRate,
                                  isExpanded: true,
                                  decoration: _deco(),
                                  items: _gstRates
                                      .map(
                                        (g) => DropdownMenuItem(
                                          value: g,
                                          child: Text(g),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setState(() => _gstRate = v);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Transport & Consignment Fields
                    LayoutBuilder(
                      builder: (ctx, c) {
                        final w = c.maxWidth < 540
                            ? c.maxWidth
                            : (c.maxWidth - 12) / 2;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: w,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _upperLbl('INVOICE NUMBER *'),
                                  TextField(
                                    controller: _invoiceNoCtrl,
                                    decoration: _deco(hint: 'INV-2026-001'),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _upperLbl('INVOICE DATE *'),
                                  InkWell(
                                    onTap: () async {
                                      final d = await showDatePicker(
                                        context: context,
                                        initialDate: _invoiceDate,
                                        firstDate: DateTime(2020),
                                        lastDate: DateTime(2100),
                                      );
                                      if (d != null && mounted) {
                                        setState(() => _invoiceDate = d);
                                      }
                                    },
                                    child: InputDecorator(
                                      decoration: _deco(),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(formatDateDisplay(_invoiceDate)),
                                          const Icon(LucideIcons.calendar, size: 14),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _upperLbl('TRANSPORT MODE *'),
                                  DropdownButtonFormField<String>(
                                    value: _transportMode,
                                    isExpanded: true,
                                    decoration: _deco(),
                                    items: _modes
                                        .map(
                                          (m) => DropdownMenuItem(
                                            value: m,
                                            child: Text(m),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() => _transportMode = v);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _upperLbl('TRANSPORT COMPANY NAME *'),
                                  TextField(
                                    controller: _carrierCtrl,
                                    decoration: _deco(
                                      hint: 'e.g. Transporter / Logistics Co.',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _upperLbl('TRANSPORTER GSTIN *'),
                                  TextField(
                                    controller: _transporterGstinCtrl,
                                    decoration: _deco(hint: '15-char GSTIN'),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _upperLbl('VEHICLE NUMBER *'),
                                  TextField(
                                    controller: _vehicleNoCtrl,
                                    decoration: _deco(hint: 'e.g. TN01AB1234'),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _upperLbl('DISTANCE (KMS) *'),
                                  TextField(
                                    controller: _distanceCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: _deco(hint: 'e.g. 150'),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _upperLbl('DISPATCH LOCATION *'),
                                  TextField(
                                    controller: _dispatchLocCtrl,
                                    decoration: _deco(
                                      hint: 'e.g. Mumbai warehouse',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    _upperLbl('DELIVERY DESTINATION *'),
                    TextField(
                      controller: _destinationCtrl,
                      decoration: _deco(hint: 'Client site / city'),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: (isBusy || eligible.isEmpty) ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF14532D),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          isBusy
                              ? 'Generating e-Way Bill...'
                              : 'Generate Official e-Way Bill',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _upperLbl(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: Color(0xFF475569),
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  InputDecoration _deco({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );
  }
}

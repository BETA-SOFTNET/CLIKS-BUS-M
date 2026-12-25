import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../subscription/providers/subscription_provider.dart';
import '../models/sales_invoice_models.dart';
import '../providers/sales_invoice_state_provider.dart';

/// Exact 4-section "Dispatch Shipment & Issue Challan" modal matching UI reference,
/// backed by `POST /compliance/delivery-challans`.
class DispatchChallanDialog extends ConsumerStatefulWidget {
  const DispatchChallanDialog({super.key, this.initialInvoice});

  final SalesInvoiceModel? initialInvoice;

  static Future<void> show(BuildContext context, {SalesInvoiceModel? initialInvoice}) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DispatchChallanDialog(initialInvoice: initialInvoice),
    );
  }

  @override
  ConsumerState<DispatchChallanDialog> createState() =>
      _DispatchChallanDialogState();
}

class _DispatchChallanDialogState extends ConsumerState<DispatchChallanDialog> {
  SalesInvoiceModel? _selectedInvoice;
  final _refNoCtrl = TextEditingController();
  final _receiverCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _warehouseCtrl = TextEditingController();
  final _packageCountCtrl = TextEditingController(text: '1');
  final _weightCtrl = TextEditingController(text: '1');
  final _remarksCtrl = TextEditingController();
  final _driverCtrl = TextEditingController();
  final _courierCtrl = TextEditingController();
  final _trackingCtrl = TextEditingController();
  final _vehicleNoCtrl = TextEditingController();

  DateTime _dispatchDate = DateTime.now();
  String _initialStatus = 'Packed';
  String _challanType = 'GST Challan';
  String? _selectedProductId;
  String? _selectedDriverName;
  double _dispatchQty = 1.0;
  String? _error;

  static const _registerNewDriverValue = '__register_new_driver__';

  static const _statusOptions = ['Packed', 'Out For Delivery', 'Delivered', 'Draft'];
  static const _challanTypes = ['GST Challan', 'Non-GST Challan'];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      final invoice = widget.initialInvoice;
      if (invoice != null) _onInvoicePicked(invoice);
      ref.read(salesInvoiceStateProvider.notifier).ensureCatalogsLoaded();
    });
  }

  @override
  void dispose() {
    _refNoCtrl.dispose();
    _receiverCtrl.dispose();
    _cityCtrl.dispose();
    _pincodeCtrl.dispose();
    _addressCtrl.dispose();
    _warehouseCtrl.dispose();
    _packageCountCtrl.dispose();
    _weightCtrl.dispose();
    _remarksCtrl.dispose();
    _driverCtrl.dispose();
    _courierCtrl.dispose();
    _trackingCtrl.dispose();
    _vehicleNoCtrl.dispose();
    super.dispose();
  }

  void _onInvoicePicked(SalesInvoiceModel? inv) {
    setState(() {
      _selectedInvoice = inv;
      _error = null;
      if (inv == null) return;
      if (_refNoCtrl.text.trim().isEmpty) {
        _refNoCtrl.text = 'DC-${inv.invoiceNumber}';
      }
      _receiverCtrl.text = inv.customerName;
      if (inv.shippingAddress.isNotEmpty) {
        _addressCtrl.text = inv.shippingAddress;
      } else if (inv.billingAddress.isNotEmpty) {
        _addressCtrl.text = inv.billingAddress;
      }
      if (inv.items.isNotEmpty) {
        _selectedProductId = inv.items.first.productId;
        _dispatchQty = inv.items.first.qty;
      }
    });
  }

  Future<void> _showRegisterDriverDialog(SubscriptionScope scope) async {
    final created = await showDialog<DeliveryDriver>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RegisterNewDriverDialog(scope: scope),
    );
    if (created != null && mounted) {
      ref.invalidate(deliveryDriversProvider(scope));
      setState(() {
        _selectedDriverName = created.name;
        _driverCtrl.text = created.name;
        if (_vehicleNoCtrl.text.trim().isEmpty &&
            created.vehicleNumber.isNotEmpty) {
          _vehicleNoCtrl.text = created.vehicleNumber;
        }
      });
    }
  }

  Future<void> _submit() async {
    final challanNo = _refNoCtrl.text.trim();
    final receiver = _receiverCtrl.text.trim();
    final vehicleNo = _vehicleNoCtrl.text.trim().toUpperCase();

    if (challanNo.isEmpty) {
      setState(() => _error = 'Please enter a Delivery Reference / Challan No.');
      return;
    }
    if (receiver.isEmpty) {
      setState(() => _error = 'Please enter Receiver / Customer Name.');
      return;
    }
    if (vehicleNo.isEmpty) {
      setState(() => _error = 'Please enter Vehicle Number for dispatch.');
      return;
    }

    final inv = _selectedInvoice;
    final parsedProd =
        _selectedProductId != null ? int.tryParse(_selectedProductId!) : null;
    final itemsPayload = (inv != null && inv.items.isNotEmpty)
        ? inv.items
            .map(
              (it) => <String, dynamic>{
                if (it.productId != null && it.productId!.isNotEmpty)
                  'product_id': int.tryParse(it.productId!) ?? it.productId,
                'qty': it.qty,
              },
            )
            .toList()
        : [
            <String, dynamic>{
              if (_selectedProductId != null && _selectedProductId!.isNotEmpty)
                'product_id': parsedProd ?? _selectedProductId,
              'qty': _dispatchQty,
            }
          ];

    setState(() => _error = null);
    try {
      final created = await ref
          .read(salesInvoiceStateProvider.notifier)
          .createDeliveryChallan(
            challanNo: challanNo,
            customerId: inv?.customerId ?? '',
            customerName: receiver,
            invoiceNumber: inv?.invoiceNumber,
            challanDate: formatIsoDate(_dispatchDate),
            vehicleNo: vehicleNo,
            items: itemsPayload,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Delivery challan ${created.challanNo} issued successfully.'),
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
    final scope = ref.watch(currentSubscriptionScopeProvider);
    final driversAsync = ref.watch(deliveryDriversProvider(scope));
    final drivers = driversAsync.valueOrNull ?? const <DeliveryDriver>[];
    final eligibleInvoices =
        state.invoices.where((i) => !i.isCancelled).toList();
    final isSmall = MediaQuery.of(context).size.width < 680;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isSmall ? 12 : 28,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top Modal Header
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.truck,
                      color: Color(0xFF166534),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dispatch Shipment & Issue Challan',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Assign courier/driver, attach sales order, and initiate logistics transit',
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

            // Scrollable Form Cards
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

                    // Card 1: LINK SALES INVOICE & BASIC DETAILS
                    _sectionCard(
                      title: '📌 1. LINK SALES INVOICE & BASIC DETAILS',
                      trailing: 'Quick auto-fill from current orders',
                      children: [
                        _lbl('Select Existing Invoice / Order (Optional)'),
                        DropdownButtonFormField<String>(
                          value: eligibleInvoices.any((e) => e.id == _selectedInvoice?.id)
                              ? _selectedInvoice!.id
                              : null,
                          isExpanded: true,
                          hint: const Text(
                            '-- Choose Sales Invoice to Auto-populate Consignee & Items --',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                          decoration: _deco(),
                          selectedItemBuilder: (ctx) => eligibleInvoices
                              .map(
                                (i) => Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '${i.invoiceNumber} — ${i.customerName} (${formatIndianCurrency(i.grandTotal)})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              )
                              .toList(),
                          items: eligibleInvoices
                              .map(
                                (i) => DropdownMenuItem<String>(
                                  value: i.id,
                                  child: Text(
                                    '${i.invoiceNumber} — ${i.customerName} (${formatIndianCurrency(i.grandTotal)})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (id) {
                            final inv = eligibleInvoices
                                .where((i) => i.id == id)
                                .firstOrNull;
                            _onInvoicePicked(inv);
                          },
                        ),
                        const SizedBox(height: 12),
                        LayoutBuilder(
                          builder: (ctx, c) {
                            final w = c.maxWidth < 540
                                ? c.maxWidth
                                : (c.maxWidth - 20) / 3;
                            return Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                SizedBox(
                                  width: w,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _lbl('Delivery Reference No *'),
                                      TextField(
                                        controller: _refNoCtrl,
                                        decoration: _deco(hint: 'CLIKS/DEL/26/101'),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _lbl('Dispatch Date *'),
                                      InkWell(
                                        onTap: () async {
                                          final d = await showDatePicker(
                                            context: context,
                                            initialDate: _dispatchDate,
                                            firstDate: DateTime(2020),
                                            lastDate: DateTime(2100),
                                          );
                                          if (d != null && mounted) {
                                            setState(() => _dispatchDate = d);
                                          }
                                        },
                                        child: InputDecorator(
                                          decoration: _deco(),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(formatDateDisplay(_dispatchDate)),
                                              const Icon(
                                                LucideIcons.calendar,
                                                size: 14,
                                              ),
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
                                      _lbl('Initial Status'),
                                      DropdownButtonFormField<String>(
                                        value: _initialStatus,
                                        isExpanded: true,
                                        decoration: _deco(),
                                        items: _statusOptions
                                            .map(
                                              (s) => DropdownMenuItem(
                                                value: s,
                                                child: Text(
                                                  s,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) {
                                            setState(() => _initialStatus = v);
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Card 2: SHIPPING ADDRESS & RECEIVER
                    _sectionCard(
                      title: '📍 2. SHIPPING ADDRESS & RECEIVER',
                      children: [
                        LayoutBuilder(
                          builder: (ctx, c) {
                            final wide = c.maxWidth >= 560;
                            final receiverField = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _lbl('Receiver / Customer Name *'),
                                TextField(
                                  controller: _receiverCtrl,
                                  decoration: _deco(hint: 'e.g. Customer Name'),
                                ),
                              ],
                            );
                            final cityPinField = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _lbl('City / Pincode *'),
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: TextField(
                                        controller: _cityCtrl,
                                        decoration: _deco(hint: 'City'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: TextField(
                                        controller: _pincodeCtrl,
                                        keyboardType: TextInputType.number,
                                        decoration: _deco(hint: 'Pincode'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                            if (wide) {
                              return Row(
                                children: [
                                  Expanded(flex: 5, child: receiverField),
                                  const SizedBox(width: 12),
                                  Expanded(flex: 4, child: cityPinField),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                receiverField,
                                const SizedBox(height: 10),
                                cityPinField,
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        _lbl('Full Shipping Address *'),
                        TextField(
                          controller: _addressCtrl,
                          decoration: _deco(hint: 'Flat / Office / Street address...'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Card 3: PACKING & CHALLAN SPECS
                    _sectionCard(
                      title: '📦 3. PACKING & CHALLAN SPECS',
                      children: [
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
                                      _lbl('Warehouse'),
                                      TextField(
                                        controller: _warehouseCtrl,
                                        decoration: _deco(hint: 'Origin Warehouse'),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _lbl('Package Count'),
                                      TextField(
                                        controller: _packageCountCtrl,
                                        keyboardType: TextInputType.number,
                                        decoration: _deco(hint: '1'),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _lbl('Total Weight (Kg)'),
                                      TextField(
                                        controller: _weightCtrl,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        decoration: _deco(hint: '1'),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _lbl('Challan Type'),
                                      DropdownButtonFormField<String>(
                                        value: _challanType,
                                        isExpanded: true,
                                        decoration: _deco(),
                                        items: _challanTypes
                                            .map(
                                              (t) => DropdownMenuItem(
                                                value: t,
                                                child: Text(
                                                  t,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) {
                                            setState(() => _challanType = v);
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        _lbl('Packaging Remarks'),
                        TextField(
                          controller: _remarksCtrl,
                          decoration: _deco(
                            hint: 'Fragile items, urgent priority, delivery notes...',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Card 4: FLEET & COURIER ASSIGNMENT
                    _sectionCard(
                      title: '🚚 4. FLEET & COURIER ASSIGNMENT',
                      children: [
                        LayoutBuilder(
                          builder: (ctx, c) {
                            final w = c.maxWidth < 560
                                ? c.maxWidth
                                : (c.maxWidth - 20) / 3;
                            return Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                SizedBox(
                                  width: w,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 5),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Flexible(
                                              child: Text(
                                                'Internal Delivery Driver',
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFF334155),
                                                ),
                                              ),
                                            ),
                                            InkWell(
                                              onTap: () =>
                                                  _showRegisterDriverDialog(scope),
                                              child: const Text(
                                                '+ Add New',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFF15803D),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      DropdownButtonFormField<String>(
                                        value: drivers.any(
                                                (d) => d.name == _selectedDriverName)
                                            ? _selectedDriverName
                                            : '',
                                        isExpanded: true,
                                        decoration: _deco(),
                                        items: [
                                          const DropdownMenuItem<String>(
                                            value: '',
                                            child: Text(
                                              'Select Internal Driver',
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontSize: 12.5),
                                            ),
                                          ),
                                          ...drivers.map(
                                            (d) => DropdownMenuItem<String>(
                                              value: d.name,
                                              child: Text(
                                                d.vehicleNumber.isNotEmpty
                                                    ? '${d.name} (${d.vehicleNumber})'
                                                    : d.name,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 12.5),
                                              ),
                                            ),
                                          ),
                                          const DropdownMenuItem<String>(
                                            value: _registerNewDriverValue,
                                            child: Text(
                                              '+ Register New Driver...',
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF15803D),
                                              ),
                                            ),
                                          ),
                                        ],
                                        onChanged: (val) {
                                          if (val == _registerNewDriverValue) {
                                            _showRegisterDriverDialog(scope);
                                            return;
                                          }
                                          final picked = drivers
                                              .where((d) => d.name == val)
                                              .firstOrNull;
                                          setState(() {
                                            _selectedDriverName =
                                                (val == null || val.isEmpty)
                                                    ? null
                                                    : val;
                                            _driverCtrl.text =
                                                _selectedDriverName ?? '';
                                            if (picked != null &&
                                                picked.vehicleNumber.isNotEmpty) {
                                              _vehicleNoCtrl.text =
                                                  picked.vehicleNumber;
                                            }
                                          });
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
                                      _lbl('Courier Company'),
                                      TextField(
                                        controller: _courierCtrl,
                                        decoration: _deco(hint: 'Courier / Logistics'),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _lbl('Vehicle Number *'),
                                      TextField(
                                        controller: _vehicleNoCtrl,
                                        decoration: _deco(hint: 'e.g. TN01AB1234'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        _lbl('Tracking Reference ID'),
                        TextField(
                          controller: _trackingCtrl,
                          decoration: _deco(hint: 'e.g. TRK00012345'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Bottom Submit CTA
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: state.isSubmitting ? null : _submit,
                        icon: state.isSubmitting
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(LucideIcons.truck, size: 16),
                        label: Text(
                          state.isSubmitting
                              ? 'Dispatching...'
                              : 'Generate Challan & Dispatch Shipment',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF14532D),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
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

  Widget _sectionCard({
    required String title,
    String? trailing,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF14532D),
                  letterSpacing: 0.3,
                ),
              ),
              if (trailing != null)
                Text(
                  trailing,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF94A3B8),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _lbl(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFF334155),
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

class _RegisterNewDriverDialog extends ConsumerStatefulWidget {
  const _RegisterNewDriverDialog({required this.scope});

  final SubscriptionScope scope;

  @override
  ConsumerState<_RegisterNewDriverDialog> createState() =>
      _RegisterNewDriverDialogState();
}

class _RegisterNewDriverDialogState
    extends ConsumerState<_RegisterNewDriverDialog> {
  final _nameCtrl = TextEditingController();
  final _vehicleRegCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  String _vehicleType = 'Delivery Van';
  String _status = 'Available';
  bool _isSaving = false;
  String? _error;

  static const _vehicleTypes = [
    'Delivery Van',
    'Two-Wheeler',
    'Mini Truck',
    'Tempo',
    'Other',
  ];

  static const _statusOptions = [
    'Available',
    'On Duty',
    'Inactive',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _vehicleRegCtrl.dispose();
    _mobileCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final regNo = _vehicleRegCtrl.text.trim().toUpperCase();
    final mobile = _mobileCtrl.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Please enter driver full name.');
      return;
    }
    if (regNo.isEmpty) {
      setState(() => _error = 'Please enter vehicle registration number.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final driver = DeliveryDriver(
      name: name,
      vehicleNumber: regNo,
      vehicleType: _vehicleType,
      mobile: mobile,
      status: _status,
    );

    try {
      await ref.read(salesInvoiceRepositoryProvider).registerDeliveryDriver(
            driver,
            accountEmail: widget.scope.$1,
            branchId: widget.scope.$2,
          );
      if (!mounted) return;
      Navigator.of(context).pop(driver);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSmall = MediaQuery.of(context).size.width < 520;
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isSmall ? 14 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        LucideIcons.truck,
                        color: Color(0xFF166534),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Register New Delivery Driver',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Add an internal business driver to your delivery fleet',
                            style: TextStyle(
                              fontSize: 11.5,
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
                        icon: const Icon(LucideIcons.x, size: 15),
                        onPressed:
                            _isSaving ? null : () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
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
                _fieldLbl('Driver Full Name *'),
                TextField(
                  controller: _nameCtrl,
                  decoration: _fieldDeco(hint: 'e.g. Ramesh Kumar / Satish Yadav'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _fieldLbl('Vehicle Reg. No. *'),
                          TextField(
                            controller: _vehicleRegCtrl,
                            decoration: _fieldDeco(hint: 'MH-12-QB-8821'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _fieldLbl('Vehicle Type'),
                          DropdownButtonFormField<String>(
                            value: _vehicleType,
                            isExpanded: true,
                            decoration: _fieldDeco(),
                            items: _vehicleTypes
                                .map(
                                  (t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(
                                      t,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _vehicleType = v);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _fieldLbl('Contact Mobile'),
                          TextField(
                            controller: _mobileCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: _fieldDeco(hint: '+91 98234 56789'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _fieldLbl('Initial Status'),
                          DropdownButtonFormField<String>(
                            value: _status,
                            isExpanded: true,
                            decoration: _fieldDeco(),
                            items: _statusOptions
                                .map(
                                  (s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(
                                      s,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _status = v);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed:
                          _isSaving ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF334155),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _isSaving ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF14532D),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Register Driver',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fieldLbl(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFF334155),
        ),
      ),
    );
  }

  InputDecoration _fieldDeco({String? hint}) {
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

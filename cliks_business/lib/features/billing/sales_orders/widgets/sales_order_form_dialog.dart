import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../purchases/suppliers/utils/supplier_form_validators.dart';
import '../models/sales_order_models.dart';
import '../providers/sales_orders_state_provider.dart';

class _EditableLineItem {
  String? productId;
  final TextEditingController nameCtrl;
  final TextEditingController skuCtrl;
  final TextEditingController hsnCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController rateCtrl;
  final TextEditingController discountCtrl;
  double gstRate;

  _EditableLineItem({
    this.productId,
    String name = '',
    String sku = '',
    String hsn = '',
    double qty = 1,
    double rate = 0,
    double discountPercent = 0,
    this.gstRate = 18.0,
  })  : nameCtrl = TextEditingController(text: name),
        skuCtrl = TextEditingController(text: sku),
        hsnCtrl = TextEditingController(text: hsn),
        qtyCtrl = TextEditingController(text: _fmtInputNum(qty)),
        rateCtrl = TextEditingController(text: _fmtInputNum(rate)),
        discountCtrl = TextEditingController(text: _fmtInputNum(discountPercent));

  static String _fmtInputNum(double v) {
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(2);
  }

  SalesOrderItemModel toModel() {
    final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0.0;
    final rate = double.tryParse(rateCtrl.text.trim()) ?? 0.0;
    final disc = double.tryParse(discountCtrl.text.trim()) ?? 0.0;
    return SalesOrderItemModel(
      productId: productId,
      name: nameCtrl.text.trim(),
      sku: skuCtrl.text.trim(),
      hsn: hsnCtrl.text.trim(),
      qty: qty,
      rate: rate,
      discountPercent: disc.clamp(0.0, 100.0),
      gstRate: gstRate,
    );
  }

  void dispose() {
    nameCtrl.dispose();
    skuCtrl.dispose();
    hsnCtrl.dispose();
    qtyCtrl.dispose();
    rateCtrl.dispose();
    discountCtrl.dispose();
  }
}

class SalesOrderFormDialog extends ConsumerStatefulWidget {
  final SalesOrderModel? existingOrder;
  final VoidCallback? onCancel;
  final ValueChanged<SalesOrderModel>? onSaved;
  final bool asDialog;

  const SalesOrderFormDialog({
    super.key,
    this.existingOrder,
    this.onCancel,
    this.onSaved,
    this.asDialog = true,
  });

  static Future<SalesOrderModel?> show(
    BuildContext context, {
    SalesOrderModel? existingOrder,
  }) {
    return showDialog<SalesOrderModel>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780, maxHeight: 740),
          child: SalesOrderFormDialog(
            existingOrder: existingOrder,
            onCancel: () => Navigator.of(ctx).pop(),
            onSaved: (order) => Navigator.of(ctx).pop(order),
          ),
        ),
      ),
    );
  }

  @override
  ConsumerState<SalesOrderFormDialog> createState() => _SalesOrderFormDialogState();
}

class _SalesOrderFormDialogState extends ConsumerState<SalesOrderFormDialog> {
  String? _selectedCustomerId;
  late final TextEditingController _customerNameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _gstinCtrl;
  late final TextEditingController _billingCtrl;
  late final TextEditingController _shippingCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _shippingChargeCtrl;
  late final TextEditingController _advanceCtrl;

  DateTime _orderDate = DateTime.now();
  DateTime? _deliveryDate;
  String _status = 'pending';
  String? _validationError;

  final List<_EditableLineItem> _rows = [];

  bool get _isEditing => widget.existingOrder != null;

  static const _statusOptions = <String>[
    'pending',
    'confirmed',
    'processing',
    'shipped',
    'delivered',
    'cancelled',
  ];

  static const _gstOptions = <double>[0.0, 5.0, 12.0, 18.0, 28.0];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingOrder;
    _selectedCustomerId = existing?.customerId;
    _customerNameCtrl = TextEditingController(text: existing?.customerName ?? '');
    _phoneCtrl = TextEditingController(text: existing?.customerPhone ?? '');
    _gstinCtrl = TextEditingController(text: existing?.customerGstin ?? '');
    _billingCtrl = TextEditingController(text: existing?.billingAddress ?? '');
    _shippingCtrl = TextEditingController(text: existing?.shippingAddress ?? '');
    _notesCtrl = TextEditingController(text: existing?.notes ?? '');
    _shippingChargeCtrl = TextEditingController(
      text: (existing?.shippingCharge ?? 0) > 0
          ? existing!.shippingCharge.toStringAsFixed(2)
          : '',
    );
    _advanceCtrl = TextEditingController(
      text: (existing?.advanceAmount ?? 0) > 0
          ? existing!.advanceAmount.toStringAsFixed(2)
          : '',
    );

    if (existing != null) {
      _orderDate = existing.orderDate ?? DateTime.now();
      _deliveryDate = existing.deliveryDate;
      final normalized = existing.normalizedStatus;
      _status = _statusOptions.contains(normalized) ? normalized : 'pending';
      for (final item in existing.items) {
        _rows.add(
          _EditableLineItem(
            productId: item.productId,
            name: item.name,
            sku: item.sku,
            hsn: item.hsn,
            qty: item.qty,
            rate: item.rate,
            discountPercent: item.discountPercent,
            gstRate: _gstOptions.contains(item.gstRate) ? item.gstRate : 18.0,
          ),
        );
      }
    }

    if (_rows.isEmpty) {
      _rows.add(_EditableLineItem());
    }

    Future.microtask(() {
      if (mounted) {
        ref.read(salesOrdersStateProvider.notifier).ensureCatalogsLoaded();
      }
    });
  }

  @override
  void dispose() {
    _customerNameCtrl.dispose();
    _phoneCtrl.dispose();
    _gstinCtrl.dispose();
    _billingCtrl.dispose();
    _shippingCtrl.dispose();
    _notesCtrl.dispose();
    _shippingChargeCtrl.dispose();
    _advanceCtrl.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  String _isoDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _displayDate(DateTime? d) {
    if (d == null) return 'Select date';
    return '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
  }

  Future<void> _pickDate(bool isOrderDate) async {
    final initial = isOrderDate
        ? _orderDate
        : (_deliveryDate ?? _orderDate.add(const Duration(days: 2)));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isOrderDate) {
          _orderDate = picked;
        } else {
          _deliveryDate = picked;
        }
      });
    }
  }

  double get _subtotal =>
      _rows.fold(0.0, (sum, r) => sum + r.toModel().taxableAmount);

  double get _totalDiscount =>
      _rows.fold(0.0, (sum, r) => sum + r.toModel().discountAmount);

  double get _totalTax =>
      _rows.fold(0.0, (sum, r) => sum + r.toModel().gstAmount);

  double get _shippingCharge =>
      double.tryParse(_shippingChargeCtrl.text.trim()) ?? 0.0;

  double get _grandTotal => _subtotal + _totalTax + _shippingCharge;

  void _onCustomerSelected(SalesOrderCustomerModel customer) {
    setState(() {
      _selectedCustomerId = customer.id;
      _customerNameCtrl.text = customer.name;
      if (customer.phone.isNotEmpty) _phoneCtrl.text = customer.phone;
      if (customer.gstin.isNotEmpty) _gstinCtrl.text = customer.gstin;
      if (customer.billingAddress.isNotEmpty) {
        _billingCtrl.text = customer.billingAddress;
      }
      if (customer.shippingAddress.isNotEmpty) {
        _shippingCtrl.text = customer.shippingAddress;
      }
      _validationError = null;
    });
  }

  void _onProductSelected(_EditableLineItem row, SalesOrderProductModel product) {
    setState(() {
      row.productId = product.id;
      row.nameCtrl.text = product.name;
      row.skuCtrl.text = product.sku;
      row.hsnCtrl.text = product.hsn;
      row.rateCtrl.text = _EditableLineItem._fmtInputNum(product.sellingPrice);
      row.gstRate = _gstOptions.contains(product.gstRate) ? product.gstRate : 18.0;
      _validationError = null;
    });
  }

  Future<void> _submit() async {
    final custName = _customerNameCtrl.text.trim();
    if (custName.isEmpty) {
      setState(() => _validationError = 'Please select or enter a customer name.');
      return;
    }
    if (custName.length < 2) {
      setState(() => _validationError = 'Customer name must be at least 2 characters.');
      return;
    }

    final phone = _phoneCtrl.text.trim();
    if (phone.isNotEmpty && !RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
      setState(() => _validationError = 'Phone number must be exactly 10 digits.');
      return;
    }

    final gstin = _gstinCtrl.text.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (gstin.isNotEmpty && !RegExp(r'^[A-Z0-9]{15}$').hasMatch(gstin)) {
      setState(() => _validationError = 'GSTIN must be exactly 15 alphanumeric characters.');
      return;
    }

    final models = _rows.map((r) => r.toModel()).toList();
    if (models.isEmpty || models.any((m) => m.name.isEmpty)) {
      setState(() => _validationError = 'Each line item must have a product name.');
      return;
    }
    if (models.any((m) => m.qty <= 0)) {
      setState(() => _validationError = 'Item quantity must be greater than zero.');
      return;
    }
    if (models.any((m) => m.rate < 0)) {
      setState(() => _validationError = 'Item rate cannot be negative.');
      return;
    }
    if (_shippingCharge < 0) {
      setState(() => _validationError = 'Shipping charge cannot be negative.');
      return;
    }
    final advance = double.tryParse(_advanceCtrl.text.trim()) ?? 0.0;
    if (advance < 0) {
      setState(() => _validationError = 'Advance amount cannot be negative.');
      return;
    }
    if (advance > _grandTotal) {
      setState(() => _validationError = 'Advance amount cannot exceed grand total.');
      return;
    }
    if (_deliveryDate != null && _deliveryDate!.isBefore(_orderDate)) {
      setState(
        () => _validationError = 'Delivery date cannot be earlier than order date.',
      );
      return;
    }

    setState(() => _validationError = null);

    final order = SalesOrderModel(
      id: widget.existingOrder?.id ?? '',
      orderNumber: widget.existingOrder?.orderNumber ?? '',
      customerId: _selectedCustomerId,
      customerName: custName,
      customerPhone: phone,
      customerGstin: gstin,
      billingAddress: _billingCtrl.text.trim(),
      shippingAddress: _shippingCtrl.text.trim(),
      orderDate: _orderDate,
      deliveryDate: _deliveryDate,
      rawOrderDate: _isoDate(_orderDate),
      rawDeliveryDate: _deliveryDate != null ? _isoDate(_deliveryDate!) : '',
      status: _status,
      subtotal: _subtotal,
      taxTotal: _totalTax,
      grandTotal: _grandTotal,
      advanceAmount: advance,
      shippingCharge: _shippingCharge,
      notes: _notesCtrl.text.trim(),
      items: models,
    );

    try {
      final notifier = ref.read(salesOrdersStateProvider.notifier);
      final saved = _isEditing
          ? await notifier.updateOrder(order)
          : await notifier.createOrder(order);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Sales order ${saved.orderNumber} updated.'
                : 'Sales order ${saved.orderNumber} created.',
          ),
          backgroundColor: const Color(0xFF166534),
        ),
      );
      widget.onSaved?.call(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _validationError = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(salesOrdersStateProvider);
    final isMobile = MediaQuery.of(context).size.width < 700;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.clipboardList,
                  size: 18,
                  color: Color(0xFF047857),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isEditing
                          ? 'Edit Sales Order (${widget.existingOrder!.orderNumber})'
                          : 'New Sales Order',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      state.isLoadingCatalogs
                          ? 'Loading live customers & products...'
                          : '${state.customers.length} customers • ${state.products.length} products synced',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: state.isSubmitting ? null : widget.onCancel,
                icon: const Icon(LucideIcons.x, size: 18),
              ),
            ],
          ),
        ),

        // Body
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_validationError != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.circleAlert,
                          size: 16,
                          color: Color(0xFFDC2626),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _validationError!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF991B1B),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Customer picker
                const Text(
                  'CUSTOMER DETAILS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 8),
                if (state.customers.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    value: state.customers.any((c) => c.id == _selectedCustomerId)
                        ? _selectedCustomerId
                        : null,
                    isExpanded: true,
                    decoration: _inputDeco('Select registered customer'),
                    items: state.customers
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c.id,
                            child: Text(
                              c.phone.isNotEmpty ? '${c.name} (${c.phone})' : c.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      if (id == null) return;
                      final found = state.customers.where((c) => c.id == id).firstOrNull;
                      if (found != null) _onCustomerSelected(found);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: _customerNameCtrl,
                  inputFormatters: [LengthLimitingTextInputFormatter(100)],
                  decoration: _inputDeco('Customer / Party Name *'),
                ),
                const SizedBox(height: 8),
                if (isMobile) ...[
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    inputFormatters: SupplierFormValidators.phoneFormatters,
                    decoration: _inputDeco('Phone Number (10 digits)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _gstinCtrl,
                    inputFormatters: SupplierFormValidators.gstinFormatters,
                    decoration: _inputDeco('GSTIN (Optional, 15 chars)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _billingCtrl,
                    maxLines: 2,
                    inputFormatters: [LengthLimitingTextInputFormatter(250)],
                    decoration: _inputDeco('Customer / Billing Address'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _shippingCtrl,
                    maxLines: 2,
                    inputFormatters: [LengthLimitingTextInputFormatter(250)],
                    decoration: _inputDeco('Shipping Address (Optional)'),
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          inputFormatters: SupplierFormValidators.phoneFormatters,
                          decoration: _inputDeco('Phone Number (10 digits)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _gstinCtrl,
                          inputFormatters: SupplierFormValidators.gstinFormatters,
                          decoration: _inputDeco('GSTIN (Optional, 15 chars)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _billingCtrl,
                          maxLines: 2,
                          inputFormatters: [LengthLimitingTextInputFormatter(250)],
                          decoration: _inputDeco('Customer / Billing Address'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _shippingCtrl,
                          maxLines: 2,
                          inputFormatters: [LengthLimitingTextInputFormatter(250)],
                          decoration: _inputDeco('Shipping Address (Optional)'),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),

                // Order metadata
                const Text(
                  'ORDER SCHEDULE & STATUS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: isMobile ? double.infinity : 220,
                      child: InkWell(
                        onTap: () => _pickDate(true),
                        child: InputDecorator(
                          decoration: _inputDeco('Order Date'),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _displayDate(_orderDate),
                                style: const TextStyle(fontSize: 13),
                              ),
                              const Icon(LucideIcons.calendar, size: 14),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: isMobile ? double.infinity : 220,
                      child: InkWell(
                        onTap: () => _pickDate(false),
                        child: InputDecorator(
                          decoration: _inputDeco('Delivery Due Date'),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _displayDate(_deliveryDate),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _deliveryDate == null
                                      ? const Color(0xFF94A3B8)
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                              const Icon(LucideIcons.calendar, size: 14),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: isMobile ? double.infinity : 220,
                      child: DropdownButtonFormField<String>(
                        value: _status,
                        isExpanded: true,
                        decoration: _inputDeco('Status'),
                        items: _statusOptions
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s[0].toUpperCase() + s.substring(1),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _status = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Line items
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'ORDER ITEMS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                        letterSpacing: 0.4,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        setState(() => _rows.add(_EditableLineItem()));
                      },
                      icon: const Icon(LucideIcons.plus, size: 14),
                      label: const Text('Add Item'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ..._rows.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final row = entry.value;
                  final model = row.toModel();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: state.products.isNotEmpty
                                  ? DropdownButtonFormField<String>(
                                      value: state.products
                                              .any((p) => p.id == row.productId)
                                          ? row.productId
                                          : null,
                                      isExpanded: true,
                                      decoration: _inputDeco('Pick Catalog Product'),
                                      items: state.products
                                          .map(
                                            (p) => DropdownMenuItem<String>(
                                              value: p.id,
                                              child: Text(
                                                '${p.name} (₹${p.sellingPrice.toStringAsFixed(0)} | GST ${p.gstRate.toStringAsFixed(0)}%)',
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 12),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (pid) {
                                        if (pid == null) return;
                                        final prod = state.products
                                            .where((p) => p.id == pid)
                                            .firstOrNull;
                                        if (prod != null) {
                                          _onProductSelected(row, prod);
                                        }
                                      },
                                    )
                                  : TextField(
                                      controller: row.nameCtrl,
                                      inputFormatters: [
                                        LengthLimitingTextInputFormatter(120),
                                      ],
                                      onChanged: (_) => setState(() {}),
                                      decoration: _inputDeco('Item Name *'),
                                    ),
                            ),
                            if (_rows.length > 1) ...[
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: 'Remove item',
                                onPressed: () {
                                  setState(() {
                                    final removed = _rows.removeAt(idx);
                                    removed.dispose();
                                  });
                                },
                                icon: const Icon(
                                  LucideIcons.trash2,
                                  size: 16,
                                  color: Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (state.products.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          TextField(
                            controller: row.nameCtrl,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(120),
                            ],
                            onChanged: (_) => setState(() {}),
                            decoration: _inputDeco('Item Description / Name *'),
                          ),
                        ],
                        const SizedBox(height: 8),
                        if (isMobile) ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: row.skuCtrl,
                                  inputFormatters: [
                                    LengthLimitingTextInputFormatter(60),
                                  ],
                                  decoration: _inputDeco('SKU'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: row.hsnCtrl,
                                  inputFormatters: [
                                    LengthLimitingTextInputFormatter(30),
                                  ],
                                  decoration: _inputDeco('HSN'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: row.qtyCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: const [
                                    DecimalTextInputFormatter(
                                      allowNegative: false,
                                      decimalDigits: 2,
                                    ),
                                  ],
                                  onChanged: (_) => setState(() {}),
                                  decoration: _inputDeco('Qty'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: row.rateCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: const [
                                    DecimalTextInputFormatter(
                                      allowNegative: false,
                                      decimalDigits: 2,
                                    ),
                                  ],
                                  onChanged: (_) => setState(() {}),
                                  decoration: _inputDeco('Rate (₹)'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: row.discountCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: const [
                                    DecimalTextInputFormatter(
                                      allowNegative: false,
                                      decimalDigits: 2,
                                    ),
                                  ],
                                  onChanged: (_) => setState(() {}),
                                  decoration: _inputDeco('Discount (%)'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButtonFormField<double>(
                                  value: _gstOptions.contains(row.gstRate)
                                      ? row.gstRate
                                      : 18.0,
                                  isExpanded: true,
                                  decoration: _inputDeco('GST %'),
                                  items: _gstOptions
                                      .map(
                                        (g) => DropdownMenuItem(
                                          value: g,
                                          child: Text(
                                            '${g.toStringAsFixed(0)}%',
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setState(() => row.gstRate = v);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: row.skuCtrl,
                                  inputFormatters: [
                                    LengthLimitingTextInputFormatter(60),
                                  ],
                                  decoration: _inputDeco('SKU'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: row.hsnCtrl,
                                  inputFormatters: [
                                    LengthLimitingTextInputFormatter(30),
                                  ],
                                  decoration: _inputDeco('HSN'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: row.qtyCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: const [
                                    DecimalTextInputFormatter(
                                      allowNegative: false,
                                      decimalDigits: 2,
                                    ),
                                  ],
                                  onChanged: (_) => setState(() {}),
                                  decoration: _inputDeco('Qty'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: row.rateCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: const [
                                    DecimalTextInputFormatter(
                                      allowNegative: false,
                                      decimalDigits: 2,
                                    ),
                                  ],
                                  onChanged: (_) => setState(() {}),
                                  decoration: _inputDeco('Rate (₹)'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: row.discountCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: const [
                                    DecimalTextInputFormatter(
                                      allowNegative: false,
                                      decimalDigits: 2,
                                    ),
                                  ],
                                  onChanged: (_) => setState(() {}),
                                  decoration: _inputDeco('Disc %'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<double>(
                                  value: _gstOptions.contains(row.gstRate)
                                      ? row.gstRate
                                      : 18.0,
                                  isExpanded: true,
                                  decoration: _inputDeco('GST %'),
                                  items: _gstOptions
                                      .map(
                                        (g) => DropdownMenuItem(
                                          value: g,
                                          child: Text(
                                            '${g.toStringAsFixed(0)}%',
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setState(() => row.gstRate = v);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Line Total: ₹${model.calculatedTotal.toStringAsFixed(2)} (Tax ₹${model.gstAmount.toStringAsFixed(2)})',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF047857),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 12),

                // Payment & Charges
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
                        'PAYMENT & CHARGES',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (isMobile) ...[
                        TextField(
                          controller: _advanceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: const [
                            DecimalTextInputFormatter(
                              allowNegative: false,
                              decimalDigits: 2,
                            ),
                          ],
                          onChanged: (_) => setState(() {}),
                          decoration: _inputDeco('Advance Amount Received (₹)'),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _shippingChargeCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: const [
                            DecimalTextInputFormatter(
                              allowNegative: false,
                              decimalDigits: 2,
                            ),
                          ],
                          onChanged: (_) => setState(() {}),
                          decoration: _inputDeco('Shipping / Delivery Charge (₹)'),
                        ),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _advanceCtrl,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                inputFormatters: const [
                                  DecimalTextInputFormatter(
                                    allowNegative: false,
                                    decimalDigits: 2,
                                  ),
                                ],
                                onChanged: (_) => setState(() {}),
                                decoration: _inputDeco('Advance Amount Received (₹)'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _shippingChargeCtrl,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                inputFormatters: const [
                                  DecimalTextInputFormatter(
                                    allowNegative: false,
                                    decimalDigits: 2,
                                  ),
                                ],
                                onChanged: (_) => setState(() {}),
                                decoration: _inputDeco('Shipping / Delivery Charge (₹)'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  inputFormatters: [LengthLimitingTextInputFormatter(300)],
                  decoration: _inputDeco('Notes / Delivery Instructions (Optional)'),
                ),
                const SizedBox(height: 12),

                // Totals Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _totalRow('Subtotal', '₹${_subtotal.toStringAsFixed(2)}'),
                      _totalRow(
                        'Total Discount',
                        '- ₹${_totalDiscount.toStringAsFixed(2)}',
                        valueColor: const Color(0xFFDC2626),
                      ),
                      _totalRow('Total Tax (GST)', '₹${_totalTax.toStringAsFixed(2)}'),
                      _totalRow(
                        'Shipping Charge',
                        '₹${_shippingCharge.toStringAsFixed(2)}',
                      ),
                      const Divider(height: 16),
                      _totalRow(
                        'Grand Total',
                        '₹${_grandTotal.toStringAsFixed(2)}',
                        bold: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Footer Actions
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: state.isSubmitting ? null : widget.onCancel,
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: state.isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF047857),
                  foregroundColor: Colors.white,
                ),
                icon: state.isSubmitting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(LucideIcons.check, size: 16),
                label: Text(
                  state.isSubmitting
                      ? 'Saving...'
                      : (_isEditing ? 'Update Sales Order' : 'Create Sales Order'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDeco(String label) {
    return InputDecoration(
      labelText: label,
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );
  }

  Widget _totalRow(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: bold ? 14 : 12,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: const Color(0xFF334155),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 16 : 12,
              fontWeight: FontWeight.w700,
              color: valueColor ??
                  (bold ? const Color(0xFF047857) : const Color(0xFF0F172A)),
            ),
          ),
        ],
      ),
    );
  }
}

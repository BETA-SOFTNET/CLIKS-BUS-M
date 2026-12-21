import '../../subscription/models/subscription_limits.dart';
import '../../subscription/widgets/subscription_access_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/navigation/navigation_provider.dart';
import '../../../widgets/modals/invoice_settings_modal.dart';
import '../providers/invoice_settings_provider.dart';
import '../sales_invoice/models/sales_invoice_models.dart';
import '../sales_invoice/providers/sales_invoice_state_provider.dart';

class _EditableInvoiceRow {
  String? productId;
  final TextEditingController descCtrl;
  final TextEditingController hsnCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController priceCtrl;
  final TextEditingController discCtrl;
  String unit;
  double gstRate;

  _EditableInvoiceRow({
    this.productId,
    String desc = '',
    String hsn = '',
    double qty = 1,
    this.unit = 'Pcs',
    double price = 0,
    double disc = 0,
    this.gstRate = 18.0,
  })  : descCtrl = TextEditingController(text: desc),
        hsnCtrl = TextEditingController(text: hsn),
        qtyCtrl = TextEditingController(
          text: qty == qty.roundToDouble() ? qty.round().toString() : qty.toString(),
        ),
        priceCtrl = TextEditingController(
          text: price == 0 ? '' : price.toStringAsFixed(2),
        ),
        discCtrl = TextEditingController(
          text: disc == 0 ? '' : disc.toStringAsFixed(1),
        );

  void dispose() {
    descCtrl.dispose();
    hsnCtrl.dispose();
    qtyCtrl.dispose();
    priceCtrl.dispose();
    discCtrl.dispose();
  }
}

class NewInvoicePage extends ConsumerStatefulWidget {
  const NewInvoicePage({super.key});

  @override
  ConsumerState<NewInvoicePage> createState() => _NewInvoicePageState();
}

class _NewInvoicePageState extends ConsumerState<NewInvoicePage> {
  bool _livePreview = false;
  bool _isTaxInclusive = false;
  bool _isInterState = false;
  bool _loadingNextNo = false;
  String? _nextNumberError;
  String? _formError;

  SalesInvoiceModel? _editingTarget;
  String? _selectedCustomerId;

  final TextEditingController _invoiceNoController = TextEditingController();
  String _invoiceType = 'GST';
  String _paymentMode = 'Cash';
  String _terms = 'Due on Receipt';
  DateTime _invoiceDate = DateTime.now();
  DateTime _dueDate = DateTime.now();

  final TextEditingController _clientNameController = TextEditingController();
  final TextEditingController _clientEmailController = TextEditingController();
  final TextEditingController _clientGstinController = TextEditingController();
  final TextEditingController _customerPoController = TextEditingController();
  final TextEditingController _billingAddressController = TextEditingController();
  final TextEditingController _shippingAddressController = TextEditingController();
  final TextEditingController _paidAmountController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _barcodeScanController = TextEditingController();

  final List<_EditableInvoiceRow> _rows = [];

  static const _gstRates = <double>[0.0, 5.0, 12.0, 18.0, 28.0];

  Future<void>? _creationAccess;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(salesInvoiceStateProvider).editingInvoice;
    _editingTarget = existing;
    if (existing == null) {
      _creationAccess = ref.read(salesInvoiceStateProvider.notifier).checkInvoiceQuota();
    }

    if (existing != null) {
      _invoiceNoController.text = existing.invoiceNumber;
      _invoiceType = existing.invoiceType.isNotEmpty ? existing.invoiceType : 'GST';
      _paymentMode = existing.paymentMode.isNotEmpty ? existing.paymentMode : 'Cash';
      _invoiceDate = existing.invoiceDate ?? DateTime.now();
      _dueDate = existing.dueDate ?? _invoiceDate;
      _selectedCustomerId = existing.customerId;
      _clientNameController.text = existing.customerName;
      _clientEmailController.text = existing.customerEmail;
      _clientGstinController.text = existing.customerGstin;
      _customerPoController.text = existing.customerPoNumber;
      _billingAddressController.text = existing.billingAddress;
      _shippingAddressController.text = existing.shippingAddress;
      _paidAmountController.text =
          existing.amountPaid > 0 ? existing.amountPaid.toStringAsFixed(2) : '0';
      _notesController.text = existing.notes;
      for (final item in existing.items) {
        _rows.add(
          _EditableInvoiceRow(
            productId: item.productId,
            desc: item.name,
            hsn: item.hsnCode,
            qty: item.qty,
            unit: item.unit,
            price: item.rate,
            gstRate: _gstRates.contains(item.gstRate) ? item.gstRate : 18.0,
          ),
        );
      }
      if (existing.items.any((i) => i.igst > 0)) {
        _isInterState = true;
      }
    }

    if (_rows.isEmpty) {
      _rows.add(_EditableInvoiceRow());
    }

    Future.microtask(() async {
      if (!mounted) return;
      final notifier = ref.read(salesInvoiceStateProvider.notifier);
      await notifier.ensureCatalogsLoaded();
      if (_editingTarget == null && mounted) {
        await _loadNextNumber();
      }
    });
  }

  Future<void> _loadNextNumber() async {
    setState(() {
      _loadingNextNo = true;
      _nextNumberError = null;
    });
    try {
      final nextNo = await ref
          .read(salesInvoiceStateProvider.notifier)
          .fetchNextInvoiceNumber();
      if (!mounted) return;
      setState(() {
        _invoiceNoController.text = nextNo;
        _loadingNextNo = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingNextNo = false;
        _nextNumberError = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _invoiceNoController.dispose();
    _clientNameController.dispose();
    _clientEmailController.dispose();
    _clientGstinController.dispose();
    _customerPoController.dispose();
    _billingAddressController.dispose();
    _shippingAddressController.dispose();
    _paidAmountController.dispose();
    _notesController.dispose();
    _barcodeScanController.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  List<SalesInvoiceItemModel> get _computedItems {
    return _rows.map((row) {
      final qty = double.tryParse(row.qtyCtrl.text.trim()) ?? 0.0;
      final price = double.tryParse(row.priceCtrl.text.trim()) ?? 0.0;
      final discPct = double.tryParse(row.discCtrl.text.trim()) ?? 0.0;
      return SalesInvoiceItemModel.calculated(
        productId: row.productId,
        name: row.descCtrl.text.trim(),
        hsnCode: row.hsnCtrl.text.trim(),
        qty: qty,
        unit: row.unit,
        rate: price,
        discountPercent: discPct,
        gstRate: _invoiceType == 'Non-GST' ? 0.0 : row.gstRate,
        isTaxInclusive: _isTaxInclusive,
        isInterState: _isInterState,
      );
    }).toList();
  }

  double get _subtotal {
    return _computedItems.fold(0.0, (s, e) {
      final taxable = e.total - e.cgst - e.sgst - e.igst;
      return s + (taxable < 0 ? 0.0 : taxable);
    });
  }

  double get _discount =>
      _computedItems.fold(0.0, (s, e) => s + e.discount);

  double get _gstAmount =>
      _computedItems.fold(0.0, (s, e) => s + e.cgst + e.sgst + e.igst);

  double get _grandTotal =>
      _computedItems.fold(0.0, (s, e) => s + e.total);

  double get _paidAmount =>
      (double.tryParse(_paidAmountController.text.trim()) ?? 0.0)
          .clamp(0.0, double.infinity);

  double get _balanceDue =>
      (_grandTotal - _paidAmount).clamp(0.0, double.infinity);

  void _applyCustomer(SalesInvoiceCustomerModel cust) {
    setState(() {
      _selectedCustomerId = cust.id;
      _clientNameController.text = cust.name;
      if (cust.email.isNotEmpty) _clientEmailController.text = cust.email;
      if (cust.gstin.isNotEmpty) _clientGstinController.text = cust.gstin;
      if (cust.billingAddress.isNotEmpty) {
        _billingAddressController.text = cust.billingAddress;
      }
      if (cust.shippingAddress.isNotEmpty) {
        _shippingAddressController.text = cust.shippingAddress;
      }
      _formError = null;
    });
  }

  void _applyProduct(_EditableInvoiceRow row, SalesInvoiceProductModel prod) {
    setState(() {
      row.productId = prod.id;
      row.descCtrl.text = prod.name;
      if (prod.hsnCode.isNotEmpty) row.hsnCtrl.text = prod.hsnCode;
      row.unit = prod.unit.isNotEmpty ? prod.unit : 'Pcs';
      row.priceCtrl.text = prod.sellingPrice.toStringAsFixed(2);
      row.gstRate = _gstRates.contains(prod.gstRate) ? prod.gstRate : 18.0;
      _formError = null;
    });
  }

  void _handleBarcodeLookup(String code) {
    final query = code.trim().toLowerCase();
    if (query.isEmpty) return;
    final products = ref.read(salesInvoiceStateProvider).products;
    final match = products
        .where(
          (p) =>
              p.barcode.toLowerCase() == query ||
              p.sku.toLowerCase() == query ||
              p.name.toLowerCase().contains(query),
        )
        .firstOrNull;
    if (match == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No product matched "$code" in synced catalog.'),
        ),
      );
      return;
    }

    final emptyRow =
        _rows.where((r) => r.descCtrl.text.trim().isEmpty).firstOrNull;
    if (emptyRow != null) {
      _applyProduct(emptyRow, match);
    } else {
      final newRow = _EditableInvoiceRow();
      _applyProduct(newRow, match);
      setState(() => _rows.add(newRow));
    }
    _barcodeScanController.clear();
  }

  void _updateDueDateFromTerms(String newTerms) {
    int days = 0;
    if (newTerms.contains('15')) days = 15;
    if (newTerms.contains('30')) days = 30;
    if (newTerms.contains('60')) days = 60;
    setState(() {
      _terms = newTerms;
      _dueDate = _invoiceDate.add(Duration(days: days));
    });
  }

  Future<void> _saveInvoice() async {
    final invNo = _invoiceNoController.text.trim();
    final clientName = _clientNameController.text.trim();
    final items = _computedItems;

    if (invNo.isEmpty) {
      setState(() => _formError = 'Invoice number is required.');
      return;
    }
    if (clientName.isEmpty) {
      setState(() => _formError = 'Please select or enter a client name.');
      return;
    }
    if (items.isEmpty || items.any((i) => i.name.isEmpty)) {
      setState(() => _formError = 'Each item must have a product description.');
      return;
    }
    if (items.any((i) => i.qty <= 0 || i.rate < 0)) {
      setState(() => _formError = 'Item qty must be > 0 and rate >= 0.');
      return;
    }
    if (_dueDate.isBefore(_invoiceDate)) {
      setState(() => _formError = 'Due date cannot be earlier than invoice date.');
      return;
    }

    final gstin = _clientGstinController.text.trim().toUpperCase();
    if (gstin.isNotEmpty && gstin.length != 15) {
      setState(() => _formError = 'Customer GSTIN must be 15 characters if provided.');
      return;
    }

    setState(() => _formError = null);

    final statusSlug = _balanceDue <= 0.005 && _grandTotal > 0
        ? 'paid'
        : (_paidAmount > 0 ? 'partial' : 'unpaid');

    final draft = SalesInvoiceModel(
      id: _editingTarget?.id ?? '',
      invoiceNumber: invNo,
      customerId: _selectedCustomerId,
      customerName: clientName,
      customerEmail: _clientEmailController.text.trim(),
      customerGstin: gstin,
      billingAddress: _billingAddressController.text.trim(),
      shippingAddress: _shippingAddressController.text.trim(),
      customerPoNumber: _customerPoController.text.trim(),
      invoiceDate: _invoiceDate,
      dueDate: _dueDate,
      rawInvoiceDate: formatIsoDate(_invoiceDate),
      rawDueDate: formatIsoDate(_dueDate),
      invoiceType: _invoiceType,
      paymentMode: _paymentMode,
      status: statusSlug,
      subtotal: _subtotal,
      discountTotal: _discount,
      taxTotal: _gstAmount,
      grandTotal: _grandTotal,
      amountPaid: _paidAmount,
      balanceDue: _balanceDue,
      notes: _notesController.text.trim(),
      items: items,
    );

    try {
      final notifier = ref.read(salesInvoiceStateProvider.notifier);
      final saved = _editingTarget != null
          ? await notifier.updateInvoice(draft)
          : await notifier.createInvoice(draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _editingTarget != null
                ? 'Invoice ${saved.invoiceNumber} updated.'
                : 'Invoice ${saved.invoiceNumber} generated & saved.',
          ),
          backgroundColor: const Color(0xFF166534),
        ),
      );
      ref.read(navigationProvider.notifier).setRoute(AppRoute.billing);
    } on SubscriptionLimitException catch (error) {
      if (!mounted) return;
      await showSubscriptionLimit(context, error);
    } catch (e) {
      if (mounted) setState(() => _formError = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = _creationAccess;
    if (access == null) return _buildForm(context);
    return FutureBuilder<void>(
      future: access,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasError) return _buildForm(context);
        final error = snapshot.error;
        return Center(
          child: error is SubscriptionLimitException && error.showUpgrade
              ? FilledButton(
                  onPressed: () => showSubscriptionLimit(context, error),
                  child: Text(error.message),
                )
              : TextButton(
                  onPressed: () => setState(() {
                    _creationAccess = ref.read(salesInvoiceStateProvider.notifier).checkInvoiceQuota();
                  }),
                  child: const Text('Could not check invoice usage. Retry'),
                ),
        );
      },
    );
  }

  Widget _buildForm(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 800;
    final state = ref.watch(salesInvoiceStateProvider);
    final settings = ref.watch(invoiceSettingsProvider);

    final formColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_formError != null) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Text(
              _formError!,
              style: const TextStyle(
                color: Color(0xFF991B1B),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        _buildMetadataSection(screenWidth, settings),
        const SizedBox(height: 18),
        _buildClientSection(screenWidth, state),
        const SizedBox(height: 18),
        _buildItemsSection(screenWidth, state, settings),
        const SizedBox(height: 18),
        _buildTotalsAndPaymentSection(screenWidth, settings),
        const SizedBox(height: 22),
        Row(
          children: [
            OutlinedButton(
              onPressed: state.isSubmitting
                  ? null
                  : () {
                      ref
                          .read(salesInvoiceStateProvider.notifier)
                          .setEditingInvoice(null);
                      ref
                          .read(navigationProvider.notifier)
                          .setRoute(AppRoute.billing);
                    },
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 44,
                child: ElevatedButton(
                  onPressed: state.isSubmitting ? null : _saveInvoice,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6366F1),
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    state.isSubmitting
                        ? 'Saving...'
                        : (_editingTarget != null
                            ? 'Update Invoice'
                            : 'Generate & Save Invoice'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 12 : 22),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1360),
              child: Container(
                padding: EdgeInsets.all(isMobile ? 14 : 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(isMobile, state),
                    const SizedBox(height: 20),
                    if (_livePreview && !isMobile)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 11, child: formColumn),
                          const SizedBox(width: 24),
                          Expanded(
                            flex: 9,
                            child: _buildPreviewCard(state.businessProfile),
                          ),
                        ],
                      )
                    else ...[
                      formColumn,
                      if (_livePreview) ...[
                        const SizedBox(height: 24),
                        _buildPreviewCard(state.businessProfile),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isMobile, SalesInvoiceState state) {
    final backBtn = InkWell(
      onTap: () {
        ref.read(salesInvoiceStateProvider.notifier).setEditingInvoice(null);
        ref.read(navigationProvider.notifier).setRoute(AppRoute.billing);
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.arrowLeft, size: 14),
            SizedBox(width: 6),
            Text('Back to Invoices', style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );

    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () {
            showDialog(
              context: context,
              builder: (_) => const InvoiceSettingsModal(),
            );
          },
          icon: const Icon(LucideIcons.settings, size: 14),
          label: const Text('Settings'),
        ),
        OutlinedButton.icon(
          onPressed: () => setState(() => _livePreview = !_livePreview),
          icon: const Icon(LucideIcons.eye, size: 14),
          label: Text(_livePreview ? 'Hide Preview' : 'Preview'),
        ),
      ],
    );

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            backBtn,
            Text(
              _editingTarget != null ? 'Edit Invoice' : 'New Invoice',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            if (_invoiceNoController.text.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFCE7F3),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _invoiceNoController.text,
                  style: const TextStyle(
                    color: Color(0xFFBE123C),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        actions,
      ],
    );
  }

  Widget _buildMetadataSection(double width, InvoiceSettingsState settings) {
    final typeOpts = settings.invoiceTypes.contains(_invoiceType)
        ? settings.invoiceTypes
        : [...settings.invoiceTypes, _invoiceType];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        SizedBox(
          width: width < 650 ? double.infinity : 220,
          child: TextField(
            controller: _invoiceNoController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Invoice Number *',
              helperText: _loadingNextNo
                  ? 'Fetching next sequence...'
                  : _nextNumberError,
              suffixIcon: _editingTarget == null
                  ? IconButton(
                      tooltip: 'Fetch next invoice number',
                      icon: const Icon(LucideIcons.refreshCw, size: 14),
                      onPressed: _loadingNextNo ? null : _loadNextNumber,
                    )
                  : null,
              isDense: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        SizedBox(
          width: width < 650 ? double.infinity : 190,
          child: DropdownButtonFormField<String>(
            value: _invoiceType,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Invoice Type',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: typeOpts
                .map(
                  (t) => DropdownMenuItem(
                    value: t,
                    child: Text(t, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _invoiceType = v);
            },
          ),
        ),
        SizedBox(
          width: width < 650 ? double.infinity : 200,
          child: DropdownButtonFormField<bool>(
            value: _isTaxInclusive,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Tax Mode',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: false,
                child: Text('Tax Exclusive (+ GST)'),
              ),
              DropdownMenuItem(
                value: true,
                child: Text('Tax Inclusive (Price incl. GST)'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _isTaxInclusive = v);
            },
          ),
        ),
        SizedBox(
          width: width < 650 ? double.infinity : 200,
          child: DropdownButtonFormField<bool>(
            value: _isInterState,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Supply Type',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: false,
                child: Text('Intra-State (CGST + SGST)'),
              ),
              DropdownMenuItem(
                value: true,
                child: Text('Inter-State (IGST)'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _isInterState = v);
            },
          ),
        ),
        SizedBox(
          width: width < 650 ? double.infinity : 170,
          child: InkWell(
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _invoiceDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (d != null && mounted) {
                setState(() => _invoiceDate = d);
                _updateDueDateFromTerms(_terms);
              }
            },
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Invoice Date',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              child: Text(formatDateDisplay(_invoiceDate)),
            ),
          ),
        ),
        SizedBox(
          width: width < 650 ? double.infinity : 190,
          child: DropdownButtonFormField<String>(
            value: settings.termsList.contains(_terms)
                ? _terms
                : settings.termsList.first,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Terms',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: settings.termsList
                .map(
                  (t) => DropdownMenuItem(
                    value: t,
                    child: Text(t, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) _updateDueDateFromTerms(v);
            },
          ),
        ),
        SizedBox(
          width: width < 650 ? double.infinity : 170,
          child: InkWell(
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _dueDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (d != null && mounted) setState(() => _dueDate = d);
            },
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Due Date',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              child: Text(formatDateDisplay(_dueDate)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildClientSection(double width, SalesInvoiceState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state.customers.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            value: state.customers.any((c) => c.id == _selectedCustomerId)
                ? _selectedCustomerId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Select Registered Customer',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: state.customers
                .map(
                  (c) => DropdownMenuItem(
                    value: c.id,
                    child: Text(
                      c.gstin.isNotEmpty
                          ? '${c.name} (${c.gstin})'
                          : c.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (id) {
              final cust =
                  state.customers.where((c) => c.id == id).firstOrNull;
              if (cust != null) _applyCustomer(cust);
            },
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: width < 650 ? double.infinity : 260,
              child: TextField(
                controller: _clientNameController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Client Name *',
                  hintText: 'Enter customer or company name',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            SizedBox(
              width: width < 650 ? double.infinity : 240,
              child: TextField(
                controller: _clientEmailController,
                decoration: const InputDecoration(
                  labelText: 'Client Email',
                  hintText: 'billing@customer.com',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            SizedBox(
              width: width < 650 ? double.infinity : 220,
              child: TextField(
                controller: _clientGstinController,
                decoration: const InputDecoration(
                  labelText: 'Client GSTIN (Optional)',
                  hintText: '15-char GSTIN',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            SizedBox(
              width: width < 650 ? double.infinity : 200,
              child: TextField(
                controller: _customerPoController,
                decoration: const InputDecoration(
                  labelText: 'Customer P.O. No.',
                  hintText: 'Optional',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _shippingAddressController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Shipping Address',
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );
  }

  Widget _buildItemsSection(
    double width,
    SalesInvoiceState state,
    InvoiceSettingsState settings,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            const Text(
              'Invoice Items',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            SizedBox(
              width: width < 500 ? double.infinity : 230,
              child: TextField(
                controller: _barcodeScanController,
                onSubmitted: _handleBarcodeLookup,
                decoration: InputDecoration(
                  hintText: 'Quick Scan / Barcode / SKU',
                  prefixIcon: const Icon(LucideIcons.search, size: 14),
                  suffixIcon: IconButton(
                    icon: const Icon(LucideIcons.cornerDownLeft, size: 14),
                    onPressed: () =>
                        _handleBarcodeLookup(_barcodeScanController.text),
                  ),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => setState(() => _rows.add(_EditableInvoiceRow())),
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text('Add Item'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._rows.asMap().entries.map((entry) {
          final idx = entry.key;
          final row = entry.value;
          final itemModel = _computedItems[idx];

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (state.products.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    value: state.products.any((p) => p.id == row.productId)
                        ? row.productId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Pick Product from Catalog',
                      isDense: true,
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    items: state.products
                        .map(
                          (p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(
                              '${p.name} (₹${p.sellingPrice.toStringAsFixed(0)} | GST ${p.gstRate.toStringAsFixed(0)}%)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (pid) {
                      final prod = state.products
                          .where((p) => p.id == pid)
                          .firstOrNull;
                      if (prod != null) _applyProduct(row, prod);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: row.descCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Description *',
                          isDense: true,
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 1,
                      child: TextField(
                        controller: row.hsnCtrl,
                        decoration: const InputDecoration(
                          labelText: 'HSN',
                          isDense: true,
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                    if (_rows.length > 1)
                      IconButton(
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 16,
                          color: Color(0xFFEF4444),
                        ),
                        onPressed: () {
                          setState(() {
                            final r = _rows.removeAt(idx);
                            r.dispose();
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: row.qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Qty',
                          isDense: true,
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 100,
                      child: DropdownButtonFormField<String>(
                        value: settings.unitsList.contains(row.unit)
                            ? row.unit
                            : settings.unitsList.first,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Unit',
                          isDense: true,
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        items: settings.unitsList
                            .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                            .toList(),
                        onChanged: (u) {
                          if (u != null) setState(() => row.unit = u);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: row.priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Price (₹)',
                          isDense: true,
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 95,
                      child: TextField(
                        controller: row.discCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Disc %',
                          isDense: true,
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 105,
                      child: DropdownButtonFormField<double>(
                        value: _gstRates.contains(row.gstRate)
                            ? row.gstRate
                            : 18.0,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'GST %',
                          isDense: true,
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        items: _gstRates
                            .map(
                              (g) => DropdownMenuItem(
                                value: g,
                                child: Text('${g.toStringAsFixed(0)}%'),
                              ),
                            )
                            .toList(),
                        onChanged: _invoiceType == 'Non-GST'
                            ? null
                            : (g) {
                                if (g != null) setState(() => row.gstRate = g);
                              },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    _isInterState
                        ? 'IGST: ${formatIndianCurrency(itemModel.igst)} • Total: ${formatIndianCurrency(itemModel.total)}'
                        : 'CGST: ${formatIndianCurrency(itemModel.cgst)} • SGST: ${formatIndianCurrency(itemModel.sgst)} • Total: ${formatIndianCurrency(itemModel.total)}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F766E),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTotalsAndPaymentSection(
    double width,
    InvoiceSettingsState settings,
  ) {
    final paymentModes = settings.paymentModes.isNotEmpty
        ? settings.paymentModes
        : const ['Cash', 'UPI', 'Bank', 'Credit'];

    final payCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PAYMENT MODE',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: paymentModes.map((m) {
            final selected = _paymentMode == m;
            return ChoiceChip(
              label: Text(m),
              selected: selected,
              onSelected: (_) => setState(() => _paymentMode = m),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _paidAmountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Amount Paid Now (₹)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Balance Due',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                child: Text(
                  formatIndianCurrency(_balanceDue),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notesController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Notes / Terms',
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );

    final totCol = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          _summaryRow('Taxable Subtotal', formatIndianCurrency(_subtotal)),
          if (_discount > 0)
            _summaryRow(
              'Total Discount',
              '- ${formatIndianCurrency(_discount)}',
            ),
          _summaryRow('GST Amount', formatIndianCurrency(_gstAmount)),
          const Divider(height: 18),
          _summaryRow(
            'Grand Total',
            formatIndianCurrency(_grandTotal),
            bold: true,
          ),
        ],
      ),
    );

    if (width < 880) {
      return Column(
        children: [
          payCol,
          const SizedBox(height: 16),
          totCol,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 11, child: payCol),
        const SizedBox(width: 28),
        Expanded(flex: 9, child: totCol),
      ],
    );
  }

  Widget _summaryRow(String l, String r, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            l,
            style: TextStyle(
              fontSize: bold ? 15 : 12.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
          Text(
            r,
            style: TextStyle(
              fontSize: bold ? 18 : 13,
              fontWeight: FontWeight.w800,
              color: bold ? const Color(0xFF1E3A8A) : const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard(BusinessProfileSummary? profile) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (profile?.businessName ?? '').isNotEmpty
                ? profile!.businessName
                : 'TAX INVOICE PREVIEW',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          Text(
            'Invoice #${_invoiceNoController.text.isEmpty ? 'Pending' : _invoiceNoController.text}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const Divider(height: 20),
          Text(
            'Bill To: ${_clientNameController.text.trim().isEmpty ? 'Select Customer' : _clientNameController.text.trim()}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (_clientGstinController.text.trim().isNotEmpty)
            Text('GSTIN: ${_clientGstinController.text.trim()}'),
          const SizedBox(height: 12),
          _summaryRow('Subtotal', formatIndianCurrency(_subtotal)),
          _summaryRow('GST', formatIndianCurrency(_gstAmount)),
          _summaryRow('Grand Total', formatIndianCurrency(_grandTotal), bold: true),
        ],
      ),
    );
  }
}

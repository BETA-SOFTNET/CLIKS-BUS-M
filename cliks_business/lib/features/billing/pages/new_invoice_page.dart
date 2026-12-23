import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/navigation/navigation_provider.dart';
import '../../../data/account_provider.dart';
import '../../../widgets/modals/invoice_settings_modal.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../../subscription/models/subscription_limits.dart';
import '../../subscription/widgets/subscription_access_ui.dart';
import '../accounting/providers/accounting_state_provider.dart';
import '../loyalty/providers/loyalty_state_provider.dart';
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
          text: price == 0
              ? '0'
              : (price == price.roundToDouble()
                  ? price.round().toString()
                  : price.toStringAsFixed(2)),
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
  static const _primaryPurple = Color(0xFF6D28D9);
  static const _labelColor = Color(0xFF64748B);
  static const _borderColor = Color(0xFFE2E8F0);
  static const _navyColor = Color(0xFF1E3A8A);

  static const _gstRates = <double>[0.0, 5.0, 12.0, 18.0, 28.0];
  static const _defaultTerms = <String>[
    'Due on Receipt',
    'Net 15 (15 days)',
    'Net 30 (30 days)',
    'Net 60 (60 days)',
  ];
  static const _statusOptions = <String>[
    'Unpaid',
    'Paid',
    'Draft',
    'Overdue',
    'Partial',
  ];

  bool _livePreview = false;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _previewSectionKey = GlobalKey();
  bool _isTaxInclusive = false;
  bool _isInterState = false;
  bool _loadingNextNo = false;
  String? _nextNumberError;
  String? _formError;

  SalesInvoiceModel? _editingTarget;
  String? _selectedCustomerId;
  String? _selectedBankAccountId;
  int _availableCustomerPoints = 0;

  final TextEditingController _invoiceNoController = TextEditingController();
  String _invoiceType = 'GST';
  String _invoiceStatus = 'Unpaid';
  String _paymentMode = 'Bank';
  String _terms = 'Net 30 (30 days)';
  DateTime _invoiceDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));

  final TextEditingController _clientNameController = TextEditingController();
  final TextEditingController _clientEmailController = TextEditingController();
  final TextEditingController _clientGstinController = TextEditingController();
  final TextEditingController _placeOfSupplyController = TextEditingController();
  final TextEditingController _shippingAddressController = TextEditingController();
  final TextEditingController _paidAmountController = TextEditingController(text: '0');
  final TextEditingController _redeemPointsController = TextEditingController();
  final TextEditingController _barcodeScanController = TextEditingController();

  final List<_EditableInvoiceRow> _rows = [];
  Future<void>? _creationAccess;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(salesInvoiceStateProvider).editingInvoice;
    _editingTarget = existing;
    if (existing == null) {
      _creationAccess =
          ref.read(salesInvoiceStateProvider.notifier).checkInvoiceQuota();
    }

    if (existing != null) {
      _invoiceNoController.text = existing.invoiceNumber;
      _invoiceType =
          existing.invoiceType.isNotEmpty ? existing.invoiceType : 'GST';
      _invoiceStatus = _normalizeStatusOption(existing.displayStatus);
      _paymentMode =
          existing.paymentMode.isNotEmpty ? existing.paymentMode : 'Bank';
      _invoiceDate = existing.invoiceDate ?? DateTime.now();
      _dueDate =
          existing.dueDate ?? _invoiceDate.add(const Duration(days: 30));
      _selectedCustomerId = existing.customerId;
      _selectedBankAccountId = existing.bankAccountId;
      _clientNameController.text = existing.customerName;
      _clientEmailController.text = existing.customerEmail;
      _clientGstinController.text = existing.customerGstin;
      _placeOfSupplyController.text = existing.placeOfSupply;
      _shippingAddressController.text = existing.shippingAddress;
      _paidAmountController.text = existing.amountPaid > 0
          ? _fmtCompact(existing.amountPaid)
          : '0';
      if (existing.loyaltyPointsRedeemed > 0) {
        _redeemPointsController.text = existing.loyaltyPointsRedeemed.toString();
      }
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

    for (final c in [
      _invoiceNoController,
      _clientNameController,
      _clientEmailController,
      _clientGstinController,
      _placeOfSupplyController,
      _shippingAddressController,
    ]) {
      c.addListener(_onLivePreviewFieldChanged);
    }

    Future.microtask(() async {
      if (!mounted) return;
      final notifier = ref.read(salesInvoiceStateProvider.notifier);
      await Future.wait([
        notifier.ensureCatalogsLoaded(force: true),
        ref.read(invoiceSettingsProvider.notifier).loadFromApi(),
        ref.read(accountingStateProvider.notifier).loadTabIfNeeded(4),
        ref.read(loyaltyStateProvider.notifier).loadSettings(),
      ]);
      if (_editingTarget == null && mounted) {
        await _loadNextNumber();
      }
    });
  }

  String _normalizeStatusOption(String raw) {
    final lower = raw.trim().toLowerCase();
    for (final s in _statusOptions) {
      if (s.toLowerCase() == lower) return s;
    }
    return 'Unpaid';
  }

  String _fmtCompact(double v) {
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(2);
  }

  String _fmtSlashDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final mon = d.month.toString().padLeft(2, '0');
    return '$day/$mon/${d.year}';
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

  void _onLivePreviewFieldChanged() {
    if (_livePreview && mounted) {
      setState(() {});
    }
  }

  void _toggleLivePreview() {
    final next = !_livePreview;
    setState(() => _livePreview = next);
    if (next && MediaQuery.sizeOf(context).width < 1060) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _previewSectionKey.currentContext;
        if (ctx != null && mounted) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            alignment: 0.05,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    for (final c in [
      _invoiceNoController,
      _clientNameController,
      _clientEmailController,
      _clientGstinController,
      _placeOfSupplyController,
      _shippingAddressController,
    ]) {
      c.removeListener(_onLivePreviewFieldChanged);
    }
    _invoiceNoController.dispose();
    _clientNameController.dispose();
    _clientEmailController.dispose();
    _clientGstinController.dispose();
    _placeOfSupplyController.dispose();
    _shippingAddressController.dispose();
    _paidAmountController.dispose();
    _redeemPointsController.dispose();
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

  double get _rawTotal =>
      _computedItems.fold(0.0, (s, e) => s + e.total);

  int get _redeemPoints {
    final parsed = int.tryParse(_redeemPointsController.text.trim()) ?? 0;
    return parsed < 0 ? 0 : parsed;
  }

  double get _loyaltyDiscountValue {
    final ls = ref.read(loyaltyStateProvider).settings;
    if (ls == null || !ls.loyaltyEnabled) return 0.0;
    return _redeemPoints * ls.pointValueCurrency;
  }

  double get _netBeforeRoundOff =>
      (_rawTotal - _loyaltyDiscountValue).clamp(0.0, double.infinity);

  double get _roundOff {
    final rounded = _netBeforeRoundOff.roundToDouble();
    return rounded - _netBeforeRoundOff;
  }

  double get _grandTotal => _netBeforeRoundOff.roundToDouble();

  double get _paidAmount =>
      (double.tryParse(_paidAmountController.text.trim()) ?? 0.0)
          .clamp(0.0, double.infinity);

  double get _balanceDue =>
      (_grandTotal - _paidAmount).clamp(0.0, double.infinity);

  int get _pointsToEarn {
    final ls = ref.read(loyaltyStateProvider).settings;
    if (ls == null || !ls.loyaltyEnabled || ls.loyaltyRsPer1Point <= 0) return 0;
    if (ls.minInvoiceSpend != null && _grandTotal < ls.minInvoiceSpend!) {
      return 0;
    }
    return (_grandTotal / ls.loyaltyRsPer1Point).floor();
  }

  int get _maxClaimablePoints {
    final ls = ref.read(loyaltyStateProvider).settings;
    final pct = ls?.loyaltyMaxClaimPercent ?? 90.0;
    final maxByBalance = (_availableCustomerPoints * (pct / 100.0)).floor();
    if (ls != null && ls.pointValueCurrency > 0) {
      final maxByTotal = (_rawTotal / ls.pointValueCurrency).floor();
      return maxByBalance < maxByTotal ? maxByBalance : maxByTotal;
    }
    return maxByBalance;
  }

  void _applyCustomer(SalesInvoiceCustomerModel cust) {
    final profileState =
        (ref.read(salesInvoiceStateProvider).businessProfile?.state ?? '')
            .trim()
            .toLowerCase();
    setState(() {
      _selectedCustomerId = cust.id;
      _clientNameController.text = cust.name;
      if (cust.email.isNotEmpty) _clientEmailController.text = cust.email;
      if (cust.gstin.isNotEmpty) _clientGstinController.text = cust.gstin;
      if (cust.placeOfSupply.isNotEmpty) {
        _placeOfSupplyController.text = cust.placeOfSupply;
        if (profileState.isNotEmpty) {
          _isInterState =
              cust.placeOfSupply.trim().toLowerCase() != profileState;
        }
      }
      if (cust.shippingAddress.isNotEmpty) {
        _shippingAddressController.text = cust.shippingAddress;
      }
      _availableCustomerPoints = cust.loyaltyPoints;
      _formError = null;
    });
  }

  String _matchUnit(String rawUnit, List<String> unitsList) {
    final trimmed = rawUnit.trim();
    if (trimmed.isEmpty) return unitsList.first;
    for (final u in unitsList) {
      if (u.toLowerCase() == trimmed.toLowerCase()) return u;
    }
    return unitsList.first;
  }

  void _applyProduct(_EditableInvoiceRow row, SalesInvoiceProductModel prod) {
    final units = ref.read(invoiceSettingsProvider).unitsList;
    setState(() {
      row.productId = prod.id;
      row.descCtrl.text = prod.name;
      if (prod.hsnCode.isNotEmpty) row.hsnCtrl.text = prod.hsnCode;
      row.unit = _matchUnit(prod.unit, units);
      row.priceCtrl.text = _fmtCompact(prod.sellingPrice);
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

  void _onPlaceOfSupplyChanged(String val) {
    final profileState =
        (ref.read(salesInvoiceStateProvider).businessProfile?.state ?? '')
            .trim()
            .toLowerCase();
    if (profileState.isNotEmpty && val.trim().isNotEmpty) {
      final inter = val.trim().toLowerCase() != profileState;
      if (inter != _isInterState) {
        setState(() => _isInterState = inter);
      }
    }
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
      setState(
        () => _formError = 'Due date cannot be earlier than invoice date.',
      );
      return;
    }

    final gstin = _clientGstinController.text.trim().toUpperCase();
    if (gstin.isNotEmpty && gstin.length != 15) {
      setState(
        () => _formError = 'Customer GSTIN must be 15 characters if provided.',
      );
      return;
    }

    setState(() => _formError = null);

    final statusSlug = _invoiceStatus.toLowerCase() == 'draft'
        ? 'draft'
        : (_balanceDue <= 0.005 && _grandTotal > 0
            ? 'paid'
            : (_paidAmount > 0 ? 'partial' : _invoiceStatus.toLowerCase()));

    final draft = SalesInvoiceModel(
      id: _editingTarget?.id ?? '',
      invoiceNumber: invNo,
      customerId: _selectedCustomerId,
      customerName: clientName,
      customerEmail: _clientEmailController.text.trim(),
      customerGstin: gstin,
      placeOfSupply: _placeOfSupplyController.text.trim(),
      shippingAddress: _shippingAddressController.text.trim(),
      invoiceDate: _invoiceDate,
      dueDate: _dueDate,
      rawInvoiceDate: formatIsoDate(_invoiceDate),
      rawDueDate: formatIsoDate(_dueDate),
      invoiceType: _invoiceType,
      paymentMode: _paymentMode,
      bankAccountId: _selectedBankAccountId,
      loyaltyPointsRedeemed: _redeemPoints,
      status: statusSlug,
      subtotal: _subtotal,
      discountTotal: _discount,
      taxTotal: _gstAmount,
      grandTotal: _grandTotal,
      amountPaid: _paidAmount,
      balanceDue: _balanceDue,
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
    // React to account or branch switches while on Generate Invoice page
    ref.listen(activeAccountProvider, (prev, next) {
      if (prev?.email.trim().toLowerCase() != next.email.trim().toLowerCase() ||
          prev?.id != next.id) {
        Future.microtask(() async {
          if (!mounted) return;
          await Future.wait([
            ref
                .read(salesInvoiceStateProvider.notifier)
                .ensureCatalogsLoaded(force: true),
            ref
                .read(invoiceSettingsProvider.notifier)
                .loadFromApi(force: true),
            ref.read(accountingStateProvider.notifier).loadTabIfNeeded(4),
          ]);
          if (_editingTarget == null && mounted) {
            await _loadNextNumber();
          }
        });
      }
    });

    ref.listen(selectedShowroomScopeProvider, (prev, next) {
      if (prev != next) {
        Future.microtask(() async {
          if (!mounted) return;
          await Future.wait([
            ref
                .read(salesInvoiceStateProvider.notifier)
                .ensureCatalogsLoaded(force: true),
            ref
                .read(invoiceSettingsProvider.notifier)
                .loadFromApi(force: true),
            ref.read(accountingStateProvider.notifier).loadTabIfNeeded(4),
          ]);
          if (_editingTarget == null && mounted) {
            await _loadNextNumber();
          }
        });
      }
    });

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
                    _creationAccess = ref
                        .read(salesInvoiceStateProvider.notifier)
                        .checkInvoiceQuota();
                  }),
                  child: const Text('Could not check invoice usage. Retry'),
                ),
        );
      },
    );
  }

  Widget _buildForm(BuildContext context) {
    final state = ref.watch(salesInvoiceStateProvider);
    final settings = ref.watch(invoiceSettingsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isMobile = width < 720;
            final formWidth = (_livePreview && width >= 1060)
                ? ((width - 72) * 12 / 20)
                : width;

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
                _buildMetadataRow(formWidth, settings),
                const SizedBox(height: 16),
                _buildDatesAndTermsBox(formWidth, settings),
                const SizedBox(height: 18),
                _buildClientSection(formWidth, state),
                const SizedBox(height: 22),
                _buildItemsSection(formWidth, state, settings),
                const SizedBox(height: 22),
                _buildBottomPaymentAndSummary(formWidth, settings),
                const SizedBox(height: 20),
                _buildFooterButtons(state),
              ],
            );

            return SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.fromLTRB(
                isMobile ? 12 : 24,
                isMobile ? 12 : 20,
                isMobile ? 12 : 24,
                isMobile ? 120 : 32,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1320),
                  child: Container(
                    padding: EdgeInsets.all(isMobile ? 14 : 24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _borderColor),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x080F172A),
                          blurRadius: 16,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(isMobile),
                        const SizedBox(height: 20),
                        if (_livePreview && width >= 1060)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 12, child: formColumn),
                              const SizedBox(width: 24),
                              Expanded(
                                flex: 8,
                                child: _buildPreviewCard(
                                  state.businessProfile,
                                  isSideBySide: true,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          formColumn,
                          if (_livePreview) ...[
                            const SizedBox(height: 24),
                            KeyedSubtree(
                              key: _previewSectionKey,
                              child: _buildPreviewCard(
                                state.businessProfile,
                                isSideBySide: false,
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(bool isMobile) {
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
          border: Border.all(color: _borderColor),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.arrowLeft, size: 14, color: Color(0xFF334155)),
            SizedBox(width: 6),
            Text(
              'Back to Invoices',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );

    final invText = _invoiceNoController.text.trim();
    final leftGroup = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        backBtn,
        Text(
          _editingTarget != null ? 'Edit Invoice' : 'New Invoice',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
        if (invText.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFCE7F3),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              invText,
              style: const TextStyle(
                color: Color(0xFFBE123C),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );

    final rightGroup = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _headerActionButton(
          icon: LucideIcons.settings,
          label: 'Settings',
          onTap: () {
            showDialog(
              context: context,
              builder: (_) => const InvoiceSettingsModal(),
            );
          },
        ),
        _headerActionButton(
          icon: LucideIcons.eye,
          label: _livePreview ? 'Hide Real-time Preview' : 'Live Preview Mode',
          active: _livePreview,
          onTap: _toggleLivePreview,
        ),
        InkWell(
          onTap: () {
            ref
                .read(salesInvoiceStateProvider.notifier)
                .setEditingInvoice(null);
            ref.read(navigationProvider.notifier).setRoute(AppRoute.billing);
          },
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
            child: const Icon(
              LucideIcons.x,
              size: 15,
              color: Color(0xFF475569),
            ),
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leftGroup,
          const SizedBox(height: 12),
          rightGroup,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: leftGroup),
        const SizedBox(width: 12),
        rightGroup,
      ],
    );
  }

  Widget _headerActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFEDE9FE) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? _primaryPurple : _borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? _primaryPurple : const Color(0xFF475569),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: active ? _primaryPurple : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldLabel(String text, {Widget? leadingIcon}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingIcon != null) ...[
            leadingIcon,
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _labelColor,
                letterSpacing: 0.4,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDec({
    String? hint,
    Color fillColor = Colors.white,
    Widget? suffixIcon,
    Widget? prefixIcon,
    EdgeInsetsGeometry contentPadding =
        const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
      filled: true,
      fillColor: fillColor,
      isDense: true,
      contentPadding: contentPadding,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
      ),
    );
  }

  Widget _buildMetadataRow(double width, InvoiceSettingsState settings) {
    final typeOpts = settings.invoiceTypes.contains(_invoiceType)
        ? settings.invoiceTypes
        : [...settings.invoiceTypes, _invoiceType];

    final invoiceNoField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('INVOICE #'),
        TextField(
          controller: _invoiceNoController,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF475569),
          ),
          decoration: _inputDec(
            fillColor: const Color(0xFFF1F5F9),
            hint: _loadingNextNo ? 'Loading...' : 'INV-000001',
            suffixIcon: _editingTarget == null
                ? IconButton(
                    tooltip: 'Fetch next invoice number',
                    icon: Icon(
                      LucideIcons.refreshCw,
                      size: 13,
                      color: _loadingNextNo
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF64748B),
                    ),
                    onPressed: _loadingNextNo ? null : _loadNextNumber,
                  )
                : null,
          ),
        ),
        if (_nextNumberError != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _nextNumberError!,
              style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );

    final typeField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('TYPE'),
        DropdownButtonFormField<String>(
          value: _invoiceType,
          isExpanded: true,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
          decoration: _inputDec(),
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
      ],
    );

    final taxModeField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('TAX MODE'),
        DropdownButtonFormField<bool>(
          value: _isTaxInclusive,
          isExpanded: true,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
          decoration: _inputDec(),
          items: const [
            DropdownMenuItem(
              value: false,
              child: Text(
                'Tax Exclusive (GST extra)',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: true,
              child: Text(
                'Tax Inclusive (Price incl. GST)',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _isTaxInclusive = v);
          },
        ),
      ],
    );

    Color statusColor(String st) {
      switch (st.toLowerCase()) {
        case 'paid':
        case 'unpaid':
          return const Color(0xFF16A34A);
        case 'overdue':
          return const Color(0xFFDC2626);
        case 'partial':
          return const Color(0xFFD97706);
        default:
          return const Color(0xFF475569);
      }
    }

    final statusField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('STATUS'),
        DropdownButtonFormField<String>(
          value: _statusOptions.contains(_invoiceStatus)
              ? _invoiceStatus
              : _statusOptions.first,
          isExpanded: true,
          decoration: _inputDec(),
          items: _statusOptions
              .map(
                (s) => DropdownMenuItem(
                  value: s,
                  child: Text(
                    s,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: statusColor(s),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => _invoiceStatus = v);
          },
        ),
      ],
    );

    if (width >= 860) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: invoiceNoField),
          const SizedBox(width: 14),
          Expanded(child: typeField),
          const SizedBox(width: 14),
          Expanded(child: taxModeField),
          const SizedBox(width: 14),
          Expanded(child: statusField),
        ],
      );
    }

    if (width >= 540) {
      return Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: invoiceNoField),
              const SizedBox(width: 12),
              Expanded(child: typeField),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: taxModeField),
              const SizedBox(width: 12),
              Expanded(child: statusField),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        invoiceNoField,
        const SizedBox(height: 12),
        typeField,
        const SizedBox(height: 12),
        taxModeField,
        const SizedBox(height: 12),
        statusField,
      ],
    );
  }

  Widget _buildDatesAndTermsBox(double width, InvoiceSettingsState settings) {
    final termsOpts = <String>{..._defaultTerms};
    for (final t in settings.termsList) {
      if (t.trim().isNotEmpty) termsOpts.add(t);
    }
    final activeTerms =
        termsOpts.contains(_terms) ? _terms : termsOpts.first;

    final invDateField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(
          'INVOICE DATE *',
          leadingIcon: const Icon(
            LucideIcons.calendarDays,
            size: 13,
            color: Color(0xFFDC2626),
          ),
        ),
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
              _updateDueDateFromTerms(_terms);
            }
          },
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: _inputDec(
              suffixIcon: const Icon(
                LucideIcons.calendar,
                size: 15,
                color: Color(0xFF334155),
              ),
            ),
            child: Text(
              _fmtSlashDate(_invoiceDate),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ),
      ],
    );

    final termsField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(
          'TERMS',
          leadingIcon: const Icon(
            LucideIcons.hourglass,
            size: 13,
            color: Color(0xFFD97706),
          ),
        ),
        DropdownButtonFormField<String>(
          value: activeTerms,
          isExpanded: true,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
          decoration: _inputDec(),
          items: termsOpts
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
      ],
    );

    final dueDateField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(
          'DUE DATE',
          leadingIcon: const Icon(
            LucideIcons.alarmClock,
            size: 13,
            color: Color(0xFFDC2626),
          ),
        ),
        InkWell(
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: _dueDate,
              firstDate: DateTime(2020),
              lastDate: DateTime(2100),
            );
            if (d != null && mounted) setState(() => _dueDate = d);
          },
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: _inputDec(
              suffixIcon: const Icon(
                LucideIcons.calendar,
                size: 15,
                color: Color(0xFF334155),
              ),
            ),
            child: Text(
              _fmtSlashDate(_dueDate),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: width >= 720
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: invDateField),
                const SizedBox(width: 14),
                Expanded(child: termsField),
                const SizedBox(width: 14),
                Expanded(child: dueDateField),
              ],
            )
          : Column(
              children: [
                invDateField,
                const SizedBox(height: 12),
                termsField,
                const SizedBox(height: 12),
                dueDateField,
              ],
            ),
    );
  }

  Widget _buildClientSection(double width, SalesInvoiceState state) {
    final nameField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('CLIENT NAME'),
        _CustomerAutocompleteField(
          controller: _clientNameController,
          customers: state.customers,
          decoration: _inputDec(hint: 'Enter or select client'),
          onSelected: _applyCustomer,
          onChanged: (_) => setState(() {}),
        ),
      ],
    );

    final emailField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('CLIENT EMAIL'),
        TextField(
          controller: _clientEmailController,
          keyboardType: TextInputType.emailAddress,
          style: const TextStyle(fontSize: 13.5),
          decoration: _inputDec(),
        ),
      ],
    );

    final gstinField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('CLIENT GSTIN'),
        TextField(
          controller: _clientGstinController,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(fontSize: 13.5),
          decoration: _inputDec(hint: 'Optional'),
        ),
      ],
    );

    final placeOfSupplyField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('PLACE OF SUPPLY'),
        TextField(
          controller: _placeOfSupplyController,
          onChanged: _onPlaceOfSupplyChanged,
          style: const TextStyle(fontSize: 13.5),
          decoration: _inputDec(hint: 'e.g. Maharashtra'),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (width >= 760) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: nameField),
              const SizedBox(width: 14),
              Expanded(child: emailField),
              const SizedBox(width: 14),
              Expanded(child: gstinField),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: placeOfSupplyField),
              const SizedBox(width: 14),
              const Expanded(child: SizedBox.shrink()),
              const SizedBox(width: 14),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ] else ...[
          nameField,
          const SizedBox(height: 12),
          emailField,
          const SizedBox(height: 12),
          gstinField,
          const SizedBox(height: 12),
          placeOfSupplyField,
        ],
        const SizedBox(height: 14),
        _fieldLabel('SHIPPING ADDRESS'),
        TextField(
          controller: _shippingAddressController,
          maxLines: 2,
          style: const TextStyle(fontSize: 13.5),
          decoration: _inputDec(),
        ),
      ],
    );
  }

  Widget _buildItemsSection(
    double width,
    SalesInvoiceState state,
    InvoiceSettingsState settings,
  ) {
    final quickScanField = SizedBox(
      width: width < 560 ? double.infinity : 200,
      height: 36,
      child: TextField(
        controller: _barcodeScanController,
        onSubmitted: _handleBarcodeLookup,
        style: const TextStyle(fontSize: 12.5),
        decoration: InputDecoration(
          hintText: 'Quick Scan / Barcode',
          hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
          prefixIcon: const Icon(
            LucideIcons.search,
            size: 14,
            color: Color(0xFF94A3B8),
          ),
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.3),
          ),
        ),
      ),
    );

    final addItemButton = InkWell(
      onTap: () => setState(() => _rows.add(_EditableInvoiceRow())),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFCE7F3),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.plus, size: 14, color: Color(0xFFBE123C)),
            SizedBox(width: 6),
            Text(
              'Add Item',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFBE123C),
              ),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (width >= 560)
          Row(
            children: [
              const Text(
                'Invoice Items',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(width: 14),
              quickScanField,
              const Spacer(),
              addItemButton,
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'Invoice Items',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  addItemButton,
                ],
              ),
              const SizedBox(height: 10),
              quickScanField,
            ],
          ),
        const SizedBox(height: 12),
        ..._rows.asMap().entries.map((entry) {
          final idx = entry.key;
          final row = entry.value;
          return _buildItemRowCard(idx, row, width, state, settings);
        }),
      ],
    );
  }

  Widget _buildItemRowCard(
    int idx,
    _EditableInvoiceRow row,
    double width,
    SalesInvoiceState state,
    InvoiceSettingsState settings,
  ) {
    final descField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('DESCRIPTION'),
        _ProductDescriptionField(
          controller: row.descCtrl,
          products: state.products,
          isLoading: state.isLoadingCatalogs,
          onSelected: (prod) => _applyProduct(row, prod),
          onChanged: (_) => setState(() {}),
        ),
      ],
    );

    final hsnField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('HSN'),
        TextField(
          controller: row.hsnCtrl,
          style: const TextStyle(fontSize: 13),
          decoration: _inputDec(),
        ),
      ],
    );

    final qtyField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('QTY'),
        TextField(
          controller: row.qtyCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 13),
          decoration: _inputDec(),
        ),
      ],
    );

    final unitOpts = settings.unitsList.contains(row.unit)
        ? settings.unitsList
        : [row.unit, ...settings.unitsList];
    final unitField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('UNIT'),
        DropdownButtonFormField<String>(
          value: unitOpts.firstWhere(
            (u) => u == row.unit,
            orElse: () => unitOpts.first,
          ),
          isExpanded: true,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Color(0xFF0F172A),
          ),
          decoration: _inputDec(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          ),
          items: unitOpts
              .map(
                (u) => DropdownMenuItem(
                  value: u,
                  child: Text(u, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (u) {
            if (u != null) setState(() => row.unit = u);
          },
        ),
      ],
    );

    final priceField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('PRICE (₹)'),
        TextField(
          controller: row.priceCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 13),
          decoration: _inputDec(),
        ),
      ],
    );

    final deleteBtn = Padding(
      padding: const EdgeInsets.only(top: 20),
      child: IconButton(
        tooltip: _rows.length > 1 ? 'Remove item' : 'Clear item',
        icon: const Icon(
          LucideIcons.trash2,
          size: 16,
          color: Color(0xFFEF4444),
        ),
        onPressed: () {
          setState(() {
            if (_rows.length > 1) {
              final r = _rows.removeAt(idx);
              r.dispose();
            } else {
              row.productId = null;
              row.descCtrl.clear();
              row.hsnCtrl.clear();
              row.qtyCtrl.text = '1';
              row.priceCtrl.text = '0';
              row.discCtrl.clear();
            }
          });
        },
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: width >= 780
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: descField),
                const SizedBox(width: 10),
                SizedBox(width: 80, child: hsnField),
                const SizedBox(width: 10),
                SizedBox(width: 70, child: qtyField),
                const SizedBox(width: 10),
                SizedBox(width: 92, child: unitField),
                const SizedBox(width: 10),
                SizedBox(width: 96, child: priceField),
                const SizedBox(width: 4),
                deleteBtn,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                descField,
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: hsnField),
                    const SizedBox(width: 8),
                    Expanded(child: qtyField),
                    const SizedBox(width: 8),
                    Expanded(child: unitField),
                    const SizedBox(width: 8),
                    Expanded(child: priceField),
                    deleteBtn,
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildBottomPaymentAndSummary(
    double width,
    InvoiceSettingsState settings,
  ) {
    final paymentModes = settings.paymentModes.isNotEmpty
        ? settings.paymentModes
        : const ['Cash', 'UPI', 'Bank', 'Credit'];

    final bankAccounts = ref.watch(accountingStateProvider).bankAccounts.data;
    final hasSelectedBank = bankAccounts.any(
      (b) => b.id == _selectedBankAccountId,
    );

    final loyaltySettings = ref.watch(loyaltyStateProvider).settings;
    final maxClaimPct = (loyaltySettings?.loyaltyMaxClaimPercent ?? 90).round();

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PAYMENT MODE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: _navyColor,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: paymentModes.map((mode) {
            final selected = _paymentMode == mode;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: mode == paymentModes.last ? 0 : 8,
                ),
                child: InkWell(
                  onTap: () => setState(() => _paymentMode = mode),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? _primaryPurple : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected ? _primaryPurple : _borderColor,
                      ),
                    ),
                    child: Text(
                      mode,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : const Color(0xFF334155),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (_paymentMode == 'Bank' || _paymentMode == 'UPI') ...[
          const SizedBox(height: 14),
          const Text(
            'SELECT BANK ACCOUNT',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: _navyColor,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String?>(
            value: hasSelectedBank ? _selectedBankAccountId : null,
            isExpanded: true,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF0F172A),
            ),
            decoration: _inputDec(),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('-- Select Bank Account --'),
              ),
              ...bankAccounts.map(
                (b) => DropdownMenuItem<String?>(
                  value: b.id,
                  child: Text(
                    b.accountNumber.isNotEmpty
                        ? '${b.bankName} (${b.accountNumber})'
                        : (b.accountHolder.isNotEmpty
                            ? '${b.bankName} - ${b.accountHolder}'
                            : b.bankName),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            onChanged: (v) => setState(() => _selectedBankAccountId = v),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PAID AMOUNT (₹)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: _navyColor,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _paidAmountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 13),
                    decoration: _inputDec(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DUE AMOUNT (₹)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: _navyColor,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  InputDecorator(
                    decoration: _inputDec(fillColor: const Color(0xFFF8FAFC)),
                    child: Text(
                      _fmtCompact(_balanceDue),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(LucideIcons.tag, size: 13, color: Color(0xFF166534)),
                  SizedBox(width: 6),
                  Text(
                    'LOYALTY POINTS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF166534),
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 2,
                children: [
                  const Icon(
                    LucideIcons.star,
                    size: 13,
                    color: Color(0xFFF59E0B),
                  ),
                  Text(
                    'Available Points: $_availableCustomerPoints',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF166534),
                    ),
                  ),
                  Text(
                    '($maxClaimPct% Claimable)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF22C55E),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _redeemPointsController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 12.5),
                      decoration: _inputDec(
                        hint: 'Redeem Points',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      final maxPts = _maxClaimablePoints;
                      setState(() {
                        _redeemPointsController.text =
                            maxPts > 0 ? maxPts.toString() : '';
                      });
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF86EFAC),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Use Max',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final rightColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _summaryLine('Subtotal:', formatIndianCurrency(_subtotal)),
        _summaryLine(
          'Total Discount:',
          '- ${formatIndianCurrency(_discount + _loyaltyDiscountValue)}',
          valueColor: const Color(0xFFEF4444),
        ),
        _summaryLine('GST Amount:', formatIndianCurrency(_gstAmount)),
        _summaryLine(
          'Round Off:',
          '₹ ${_roundOff.toStringAsFixed(2)}',
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Total:',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: _navyColor,
              ),
            ),
            Text(
              formatIndianCurrency(_grandTotal),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: _navyColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _DashedGreenBanner(
          text: '🎉 Points to earn this bill: $_pointsToEarn pts',
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(width < 600 ? 14 : 20),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F7FE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: width >= 860
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: leftColumn),
                const SizedBox(width: 28),
                Expanded(flex: 9, child: rightColumn),
              ],
            )
          : Column(
              children: [
                leftColumn,
                const SizedBox(height: 20),
                const Divider(height: 1, color: _borderColor),
                const SizedBox(height: 16),
                rightColumn,
              ],
            ),
    );
  }

  Widget _summaryLine(
    String label,
    String value, {
    Color valueColor = const Color(0xFF0F172A),
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF334155),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterButtons(SalesInvoiceState state) {
    return Row(
      children: [
        SizedBox(
          height: 46,
          child: OutlinedButton(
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
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF334155),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              padding: const EdgeInsets.symmetric(horizontal: 22),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Cancel',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 46,
            child: ElevatedButton(
              onPressed: state.isSubmitting ? null : _saveInvoice,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryPurple,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                state.isSubmitting
                    ? 'Saving...'
                    : (_editingTarget != null
                        ? 'Update Invoice'
                        : 'Generate & Save Invoice'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewCard(
    BusinessProfileSummary? profile, {
    bool isSideBySide = false,
  }) {
    final bizName = (profile?.businessName ?? '').trim();
    final displayBizName = bizName.isNotEmpty ? bizName : 'TAX INVOICE PREVIEW';
    final monogram = displayBizName.substring(0, 1).toUpperCase();
    final bizAddress = (profile?.address ?? '').trim();
    final bizState = (profile?.state ?? '').trim();
    final bizGstin = (profile?.gstin ?? '').trim();
    final bizEmail = (profile?.email ?? '').trim();
    final invoiceNo = _invoiceNoController.text.trim().isEmpty
        ? 'Pending'
        : _invoiceNoController.text.trim();
    final clientName = _clientNameController.text.trim().isEmpty
        ? 'Select Customer'
        : _clientNameController.text.trim();
    final clientEmail = _clientEmailController.text.trim();
    final clientGstin = _clientGstinController.text.trim();
    final placeOfSupply = _placeOfSupplyController.text.trim();
    final shippingAddress = _shippingAddressController.text.trim();
    final items = _computedItems.where((i) => i.name.trim().isNotEmpty).toList();
    final totalDiscount = _discount + _loyaltyDiscountValue;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Real-Time Display bar
          Row(
            children: [
              const Expanded(
                child: Text(
                  'REAL-TIME GENERATION DISPLAY',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
              InkWell(
                onTap: () {
                  if (isSideBySide) {
                    setState(() => _livePreview = false);
                  } else if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      0,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                    );
                  }
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.arrowLeft,
                        size: 12,
                        color: Color(0xFF475569),
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Back to Form',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // White Invoice Sheet
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x060F172A),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Business header with monogram
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E3A8A),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        monogram,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayBizName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          if (bizAddress.isNotEmpty || bizState.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              [
                                if (bizAddress.isNotEmpty) bizAddress,
                                if (bizState.isNotEmpty) bizState,
                              ].join(', '),
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (bizGstin.isNotEmpty || bizEmail.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  if (bizGstin.isNotEmpty)
                    Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(
                            text: 'GSTIN: ',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF475569),
                            ),
                          ),
                          TextSpan(
                            text: bizGstin,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (bizEmail.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'EMAIL: $bizEmail',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ],

                const SizedBox(height: 16),
                const Text(
                  'INVOICE',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.2,
                    color: Color(0xFFCBD5E1),
                  ),
                ),
                const SizedBox(height: 8),

                // Invoice No + Status
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'INVOICE NO.  $invoiceNo',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDE9FE),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _invoiceStatus.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _primaryPurple,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'DATE ISSUED: ${_fmtSlashDate(_invoiceDate)}   •   DUE: ${_fmtSlashDate(_dueDate)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),

                const Divider(height: 22),

                // Bill Recipient
                const Text(
                  'BILL RECIPIENT',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  clientName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: Color(0xFF0F172A),
                  ),
                ),
                if (clientEmail.isNotEmpty)
                  Text(
                    clientEmail,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF475569),
                    ),
                  ),
                if (clientGstin.isNotEmpty)
                  Text(
                    'GSTIN: $clientGstin',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF475569),
                    ),
                  ),
                if (placeOfSupply.isNotEmpty)
                  Text(
                    'Place of Supply: $placeOfSupply',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF475569),
                    ),
                  ),
                if (shippingAddress.isNotEmpty)
                  Text(
                    'Ship To: $shippingAddress',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF475569),
                    ),
                  ),

                const SizedBox(height: 12),

                // Payment Mode & Terms mini-card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PAYMENT MODE',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _paymentMode,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Terms: $_terms',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Items Table Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Text(
                          'ITEM',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'QTY',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          'AMOUNT',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    child: Text(
                      'Add line items in the form to see live calculations.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF94A3B8),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  )
                else
                  ...items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Text(
                              item.name,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0F172A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              '${_fmtCompact(item.qty)} ${item.unit}',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              formatIndianCurrency(item.total),
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                const Divider(height: 20),
                _summaryLine('Subtotal:', formatIndianCurrency(_subtotal)),
                if (totalDiscount > 0)
                  _summaryLine(
                    'Discount:',
                    '- ${formatIndianCurrency(totalDiscount)}',
                  ),
                _summaryLine('GST Amount:', formatIndianCurrency(_gstAmount)),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Grand Total:',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      formatIndianCurrency(_grandTotal),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _navyColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Searchable product dropdown matching Screenshot 3:
/// Displays product name + `📦 Catalog: <SKU> - Stock: <qty> - Purchase Price: ₹<price>`.
class _ProductDescriptionField extends StatefulWidget {
  final TextEditingController controller;
  final List<SalesInvoiceProductModel> products;
  final bool isLoading;
  final ValueChanged<SalesInvoiceProductModel> onSelected;
  final ValueChanged<String> onChanged;

  const _ProductDescriptionField({
    required this.controller,
    required this.products,
    required this.isLoading,
    required this.onSelected,
    required this.onChanged,
  });

  @override
  State<_ProductDescriptionField> createState() =>
      _ProductDescriptionFieldState();
}

class _ProductDescriptionFieldState extends State<_ProductDescriptionField> {
  final LayerLink _layerLink = LayerLink();
  final FocusNode _focusNode = FocusNode();
  OverlayEntry? _overlayEntry;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
  }

  @override
  void didUpdateWidget(covariant _ProductDescriptionField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_overlayEntry != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _overlayEntry?.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    _removeOverlay();
    _focusNode.removeListener(_handleFocusChange);
    widget.controller.removeListener(_handleTextChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (_focusNode.hasFocus) {
      _showOverlay();
    } else {
      Future.delayed(const Duration(milliseconds: 150), () {
        if (mounted && !_focusNode.hasFocus) {
          _removeOverlay();
        }
      });
    }
  }

  void _handleTextChange() {
    if (_focusNode.hasFocus) {
      if (_overlayEntry == null) {
        _showOverlay();
      } else {
        _overlayEntry?.markNeedsBuild();
      }
    }
  }

  void _showOverlay() {
    if (_overlayEntry != null || !mounted) return;
    final overlay = Overlay.of(context);
    final renderBox = context.findRenderObject() as RenderBox?;
    final size = renderBox?.size ?? const Size(320, 40);

    _overlayEntry = OverlayEntry(
      builder: (context) {
        final query = widget.controller.text.trim().toLowerCase();
        final matches = widget.products.where((p) {
          if (query.isEmpty) return true;
          return p.name.toLowerCase().contains(query) ||
              p.sku.toLowerCase().contains(query) ||
              p.barcode.toLowerCase().contains(query) ||
              p.hsnCode.toLowerCase().contains(query);
        }).toList();

        return Positioned(
          width: size.width < 260 ? 280 : size.width,
          child: CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            offset: Offset(0, size.height + 4),
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(10),
              color: Colors.white,
              child: Container(
                constraints: const BoxConstraints(maxHeight: 260),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: widget.isLoading && widget.products.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Loading products...',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      )
                    : matches.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: Text(
                              'No matching products in catalog',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            shrinkWrap: true,
                            itemCount: matches.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: Color(0xFFF1F5F9),
                            ),
                            itemBuilder: (context, index) {
                              final prod = matches[index];
                              final skuLabel =
                                  prod.sku.isNotEmpty ? prod.sku : 'N/A';
                              final stockLabel = prod.isUnlimited
                                  ? 'Unlimited'
                                  : prod.stockQuantity.toString();
                              final priceLabel = prod.purchasePrice ==
                                      prod.purchasePrice.roundToDouble()
                                  ? prod.purchasePrice.round().toString()
                                  : prod.purchasePrice.toStringAsFixed(2);

                              return InkWell(
                                onTap: () {
                                  widget.onSelected(prod);
                                  _focusNode.unfocus();
                                  _removeOverlay();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 9,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        prod.name,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0F172A),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          const Icon(
                                            LucideIcons.package,
                                            size: 12,
                                            color: Color(0xFFD97706),
                                          ),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              'Catalog: $skuLabel - Stock: $stockLabel - Purchase Price: ₹$priceLabel',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: Color(0xFF64748B),
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ),
          ),
        );
      },
    );

    overlay.insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: TextField(
        controller: widget.controller,
        focusNode: _focusNode,
        onChanged: widget.onChanged,
        onTap: () {
          if (_overlayEntry == null) _showOverlay();
        },
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          suffixIcon: IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            icon: const Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: Color(0xFF166534),
            ),
            onPressed: () {
              if (_focusNode.hasFocus && _overlayEntry != null) {
                _focusNode.unfocus();
                _removeOverlay();
              } else {
                _focusNode.requestFocus();
                _showOverlay();
              }
            },
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF1D4ED8), width: 1.5),
          ),
        ),
      ),
    );
  }
}

/// Optional customer autocomplete on Client Name while allowing free-text entry.
class _CustomerAutocompleteField extends StatefulWidget {
  final TextEditingController controller;
  final List<SalesInvoiceCustomerModel> customers;
  final InputDecoration decoration;
  final ValueChanged<SalesInvoiceCustomerModel> onSelected;
  final ValueChanged<String> onChanged;

  const _CustomerAutocompleteField({
    required this.controller,
    required this.customers,
    required this.decoration,
    required this.onSelected,
    required this.onChanged,
  });

  @override
  State<_CustomerAutocompleteField> createState() =>
      _CustomerAutocompleteFieldState();
}

class _CustomerAutocompleteFieldState
    extends State<_CustomerAutocompleteField> {
  final LayerLink _layerLink = LayerLink();
  final FocusNode _focusNode = FocusNode();
  OverlayEntry? _overlayEntry;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocus);
    widget.controller.addListener(_onText);
  }

  @override
  void dispose() {
    _removeOverlay();
    _focusNode.removeListener(_onFocus);
    widget.controller.removeListener(_onText);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (_focusNode.hasFocus && widget.customers.isNotEmpty) {
      _showOverlay();
    } else {
      Future.delayed(const Duration(milliseconds: 150), () {
        if (mounted && !_focusNode.hasFocus) _removeOverlay();
      });
    }
  }

  void _onText() {
    if (_focusNode.hasFocus && widget.customers.isNotEmpty) {
      if (_overlayEntry == null) {
        _showOverlay();
      } else {
        _overlayEntry?.markNeedsBuild();
      }
    }
  }

  void _showOverlay() {
    if (_overlayEntry != null || !mounted || widget.customers.isEmpty) return;
    final overlay = Overlay.of(context);
    final renderBox = context.findRenderObject() as RenderBox?;
    final size = renderBox?.size ?? const Size(260, 40);

    _overlayEntry = OverlayEntry(
      builder: (context) {
        final q = widget.controller.text.trim().toLowerCase();
        final matches = widget.customers.where((c) {
          if (q.isEmpty) return true;
          return c.name.toLowerCase().contains(q) ||
              c.email.toLowerCase().contains(q) ||
              c.gstin.toLowerCase().contains(q);
        }).toList();

        if (matches.isEmpty) return const SizedBox.shrink();

        return Positioned(
          width: size.width,
          child: CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            offset: Offset(0, size.height + 4),
            child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(10),
              color: Colors.white,
              child: Container(
                constraints: const BoxConstraints(maxHeight: 220),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  shrinkWrap: true,
                  itemCount: matches.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                  itemBuilder: (context, index) {
                    final cust = matches[index];
                    return InkWell(
                      onTap: () {
                        widget.onSelected(cust);
                        _focusNode.unfocus();
                        _removeOverlay();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cust.name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0F172A),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (cust.email.isNotEmpty || cust.gstin.isNotEmpty)
                              Text(
                                [
                                  if (cust.email.isNotEmpty) cust.email,
                                  if (cust.gstin.isNotEmpty) cust.gstin,
                                ].join(' • '),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: TextField(
        controller: widget.controller,
        focusNode: _focusNode,
        onChanged: widget.onChanged,
        style: const TextStyle(fontSize: 13.5),
        decoration: widget.decoration,
      ),
    );
  }
}

class _DashedGreenBanner extends StatelessWidget {
  final String text;
  const _DashedGreenBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRectPainter(
        color: const Color(0xFF86EFAC),
        radius: 8,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF166534),
          ),
        ),
      ),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  final Color color;
  final double radius;
  const _DashedRectPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashWidth = 5.0;
    const dashSpace = 3.5;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0.0, metric.length)),
          paint,
        );
        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

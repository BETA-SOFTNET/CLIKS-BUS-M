import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../widgets/app_ui_kit.dart';
import '../models/product_models.dart';
import '../providers/products_state_provider.dart';

class _BomItem {
  final String productId;
  final String productName;
  final double qty;
  final String unit;

  const _BomItem({
    required this.productId,
    required this.productName,
    required this.qty,
    required this.unit,
  });
}

class ProductFormDialog extends ConsumerStatefulWidget {
  final ProductModel? initialProduct;

  const ProductFormDialog({super.key, this.initialProduct});

  @override
  ConsumerState<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends ConsumerState<ProductFormDialog> {
  bool _isPhysicalProduct = true;

  // Basic Info
  late final TextEditingController _nameCtrl;
  late final TextEditingController _shortNameCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _hsnCtrl;
  late final TextEditingController _categoryTextCtrl;

  // Pricing
  late final TextEditingController _purchaseCtrl;
  late final TextEditingController _sellingCtrl;
  late final TextEditingController _wholesaleCtrl;
  late final TextEditingController _dealerCtrl;
  late final TextEditingController _mrpCtrl;
  late final TextEditingController _discountCtrl;
  int _gstRate = 18;
  String _taxType = 'Tax Inclusive';

  // Inventory & Stock Controls
  bool _isUnlimited = false;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _minStockCtrl;
  late final TextEditingController _reorderCtrl;
  late final TextEditingController _damagedCtrl;
  late final TextEditingController _expiredCtrl;
  late final TextEditingController _batchCtrl;
  late final TextEditingController _zoneCtrl;
  late final TextEditingController _rackCtrl;
  late final TextEditingController _shelfCtrl;
  late final TextEditingController _binCtrl;
  late final TextEditingController _imageUrlCtrl;

  String _unit = 'Pcs (Pieces)';
  bool _isExpiryApplicable = false;
  DateTime? _mfgDate;
  DateTime? _expiryDate;
  bool _hasWarranty = false;
  String _warrantyPeriod = '1 Year';
  final TextEditingController _customWarrantyCtrl = TextEditingController();

  // Group Product / Recipe (BOM)
  bool _isBomEnabled = false;
  String? _selectedBomProductId;
  final TextEditingController _bomQtyCtrl = TextEditingController();
  String _bomUnit = 'PCS';
  final List<_BomItem> _bomItems = [];

  int? _selectedCategoryId;
  String _selectedCategoryName = '';
  int? _selectedWarehouseId;

  bool _isSubmitting = false;
  bool _isSearchingHsn = false;
  List<HsnSearchResultModel> _hsnResults = const [];
  String? _hsnError;
  String? _submitError;

  bool get _isEditing => widget.initialProduct != null;

  @override
  void initState() {
    super.initState();
    final p = widget.initialProduct;
    _isPhysicalProduct = !(p?.isService ?? false);
    _nameCtrl = TextEditingController(text: p?.name ?? '')
      ..addListener(_onCharChanged);
    _shortNameCtrl = TextEditingController(text: p?.shortName ?? '')
      ..addListener(_onCharChanged);
    _skuCtrl = TextEditingController(text: p?.sku ?? '')
      ..addListener(_onCharChanged);
    _brandCtrl = TextEditingController(text: p?.brand ?? '')
      ..addListener(_onCharChanged);
    _barcodeCtrl = TextEditingController(text: p?.barcode ?? '')
      ..addListener(_onCharChanged);
    _hsnCtrl = TextEditingController(text: p?.hsnCode ?? '')
      ..addListener(_onCharChanged);
    _categoryTextCtrl = TextEditingController(
      text: (p?.category ?? '') == 'Uncategorized' ? '' : (p?.category ?? ''),
    );

    _purchaseCtrl = TextEditingController(
      text: p != null ? p.purchasePrice.toStringAsFixed(0) : '0',
    );
    _sellingCtrl = TextEditingController(
      text: p != null ? p.sellingPrice.toStringAsFixed(0) : '0',
    );
    _wholesaleCtrl = TextEditingController(
      text: p != null ? p.wholesalePrice.toStringAsFixed(0) : '0',
    );
    _dealerCtrl = TextEditingController(
      text: p != null ? p.dealerPrice.toStringAsFixed(0) : '0',
    );
    _mrpCtrl = TextEditingController(
      text: p != null ? p.mrp.toStringAsFixed(0) : '0',
    );
    _discountCtrl = TextEditingController(
      text: p != null ? p.discountPercent.toStringAsFixed(0) : '0',
    );

    _stockCtrl = TextEditingController(
      text: p != null ? p.stockQuantity.toString() : '0',
    );
    _minStockCtrl = TextEditingController(
      text: p != null ? p.minStockLevel.toString() : '5',
    );
    _reorderCtrl = TextEditingController(
      text: p != null ? p.reorderLevel.toString() : '8',
    );
    _damagedCtrl = TextEditingController(
      text: p != null ? p.damagedQuantity.toString() : '0',
    );
    _expiredCtrl = TextEditingController(
      text: p != null ? p.expiredQuantity.toString() : '0',
    );
    _batchCtrl = TextEditingController(text: 'B-8902');
    _zoneCtrl = TextEditingController();
    _rackCtrl = TextEditingController();
    _shelfCtrl = TextEditingController();
    _binCtrl = TextEditingController();
    _imageUrlCtrl = TextEditingController(text: p?.imageUrl ?? '');

    _selectedCategoryId = p?.categoryId;
    _selectedCategoryName = p?.category ?? '';
    _selectedWarehouseId = p?.warehouseId;
    if (_selectedWarehouseId == null && p != null) {
      final targetWh = p.warehouseName.trim().toLowerCase();
      if (targetWh.isNotEmpty) {
        for (final w in ref.read(productsStateProvider).warehouses) {
          if (w.name.trim().toLowerCase() == targetWh) {
            _selectedWarehouseId = w.id;
            break;
          }
        }
      }
    }
    _gstRate = p?.gstRate ?? 18;
    _taxType = (p?.taxType == 'Tax Exclusive') ? 'Tax Exclusive' : 'Tax Inclusive';
    _unit = _mapApiUnitToDisplay(p?.unit ?? 'PCS');
    _isUnlimited = p?.isUnlimited ?? false;
  }

  void _onCharChanged() {
    if (mounted) setState(() {});
  }

  String _mapApiUnitToDisplay(String apiUnit) {
    switch (apiUnit.trim().toUpperCase()) {
      case 'KG':
        return 'Kg (Kilograms)';
      case 'LTR':
        return 'Ltr (Liters)';
      case 'BOX':
        return 'Box';
      case 'SET':
        return 'Set';
      case 'MTR':
        return 'Mtr (Meters)';
      default:
        return 'Pcs (Pieces)';
    }
  }

  String _mapDisplayUnitToApi(String displayUnit) {
    if (displayUnit.startsWith('Kg')) return 'KG';
    if (displayUnit.startsWith('Ltr')) return 'LTR';
    if (displayUnit == 'Box') return 'BOX';
    if (displayUnit == 'Set') return 'SET';
    if (displayUnit.startsWith('Mtr')) return 'MTR';
    return 'PCS';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _shortNameCtrl.dispose();
    _skuCtrl.dispose();
    _brandCtrl.dispose();
    _barcodeCtrl.dispose();
    _hsnCtrl.dispose();
    _categoryTextCtrl.dispose();
    _purchaseCtrl.dispose();
    _sellingCtrl.dispose();
    _wholesaleCtrl.dispose();
    _dealerCtrl.dispose();
    _mrpCtrl.dispose();
    _discountCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    _reorderCtrl.dispose();
    _damagedCtrl.dispose();
    _expiredCtrl.dispose();
    _batchCtrl.dispose();
    _zoneCtrl.dispose();
    _rackCtrl.dispose();
    _shelfCtrl.dispose();
    _binCtrl.dispose();
    _imageUrlCtrl.dispose();
    _customWarrantyCtrl.dispose();
    _bomQtyCtrl.dispose();
    super.dispose();
  }

  void _generateLocalEan13() {
    final rng = Random();
    final digits = List<int>.generate(12, (i) {
      if (i == 0) return 8;
      if (i == 1) return 9;
      if (i == 2) return 0;
      return rng.nextInt(10);
    });
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      sum += digits[i] * (i.isEven ? 1 : 3);
    }
    final check = (10 - (sum % 10)) % 10;
    _barcodeCtrl.text = '${digits.join()}$check';
  }

  Future<void> _lookupHsn() async {
    final q = _hsnCtrl.text.trim();
    if (q.isEmpty) {
      setState(() {
        _hsnError = 'Enter an HSN/SAC code or keyword to search.';
        _hsnResults = const [];
      });
      return;
    }
    setState(() {
      _isSearchingHsn = true;
      _hsnError = null;
    });
    try {
      final results =
          await ref.read(productsStateProvider.notifier).searchHsn(q);
      if (!mounted) return;
      setState(() {
        _isSearchingHsn = false;
        _hsnResults = results;
        if (results.isEmpty) {
          _hsnError = 'No matching HSN/SAC found.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearchingHsn = false;
        _hsnResults = const [];
        _hsnError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(
        () => _submitError = _isPhysicalProduct
            ? 'Please enter item name.'
            : 'Please enter service name.',
      );
      return;
    }
    final purchase = double.tryParse(_purchaseCtrl.text.trim()) ?? -1;
    final selling = double.tryParse(_sellingCtrl.text.trim()) ?? -1;
    final mrp = double.tryParse(_mrpCtrl.text.trim()) ?? 0;
    final stock = int.tryParse(_stockCtrl.text.trim()) ?? 0;
    final minStock = int.tryParse(_minStockCtrl.text.trim()) ?? 0;

    if (purchase < 0 || selling < 0 || mrp < 0) {
      setState(() => _submitError = 'Prices cannot be negative.');
      return;
    }
    if (!_isUnlimited && _isPhysicalProduct && stock < 0) {
      setState(() => _submitError = 'Stock quantity cannot be negative.');
      return;
    }
    if (_isPhysicalProduct && _isExpiryApplicable && _expiryDate == null) {
      setState(() => _submitError = 'Please select an expiry date.');
      return;
    }
    if (_isPhysicalProduct &&
        _hasWarranty &&
        _warrantyPeriod == 'Custom' &&
        _customWarrantyCtrl.text.trim().isEmpty) {
      setState(() => _submitError = 'Please enter a custom warranty period.');
      return;
    }

    final catName = _selectedCategoryName.trim().isNotEmpty
        ? _selectedCategoryName.trim()
        : _categoryTextCtrl.text.trim();

    final effectiveQty = (_isUnlimited || !_isPhysicalProduct) ? 0 : stock;
    final effectiveUnit = _mapDisplayUnitToApi(_unit);
    final effectiveCategory = catName.isNotEmpty ? catName : 'General';
    final effectiveStockStatus = (_isUnlimited || !_isPhysicalProduct)
        ? 'In Stock'
        : (effectiveQty <= 0
            ? 'Out of Stock'
            : (effectiveQty <= minStock ? 'Low Stock' : 'In Stock'));

    String warehouseValue = 'GENERAL';
    if (_selectedWarehouseId != null) {
      final matched = ref
          .read(productsStateProvider)
          .warehouses
          .where((w) => w.id == _selectedWarehouseId)
          .toList();
      final whName = matched.isNotEmpty ? matched.first.name.trim() : '';
      if (whName.isNotEmpty) {
        warehouseValue = whName;
      }
    }

    final payload = <String, dynamic>{
      'name': name,
      'display_name': name,
      'short_name': name,
      if (_skuCtrl.text.trim().isNotEmpty) 'sku': _skuCtrl.text.trim(),
      if (_barcodeCtrl.text.trim().isNotEmpty)
        'barcode': _barcodeCtrl.text.trim(),
      if (_hsnCtrl.text.trim().isNotEmpty) 'hsn_code': _hsnCtrl.text.trim(),
      'category': effectiveCategory,
      if (_selectedCategoryId != null) 'category_id': _selectedCategoryId,
      'product_type': _isPhysicalProduct ? 'product' : 'service',
      'unit': effectiveUnit,
      'primary_unit': effectiveUnit,
      'purchase_price': purchase,
      'selling_price': selling,
      'price': selling,
      'mrp': mrp > 0 ? mrp : selling,
      'gst_rate': _gstRate,
      'gst_percentage': _gstRate,
      'tax_percentage': _gstRate,
      'tax_type': 'inclusive',
      'quantity': effectiveQty,
      'stock_quantity': effectiveQty,
      'min_stock_level': minStock,
      'min_stock': minStock,
      'low_stock_threshold': minStock,
      'status': 'active',
      'stock_status': effectiveStockStatus,
      'is_unlimited': _isUnlimited || !_isPhysicalProduct,
      'warehouse_id': warehouseValue,
      'warehouse': warehouseValue,
      'has_warranty': _hasWarranty ? 'Yes' : 'No',
      if (_hasWarranty)
        'warranty_period': _warrantyPeriod == 'Custom'
            ? _customWarrantyCtrl.text.trim()
            : _warrantyPeriod,
      'is_perishable': _isExpiryApplicable ? 1 : 0,
      if (_isExpiryApplicable && _mfgDate != null)
        'mfg_date': _fmtIsoDate(_mfgDate!),
      if (_isExpiryApplicable && _expiryDate != null)
        'expiry_date': _fmtIsoDate(_expiryDate!),
      if (_imageUrlCtrl.text.trim().isNotEmpty)
        'image_url': _imageUrlCtrl.text.trim(),
    };

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    try {
      final notifier = ref.read(productsStateProvider.notifier);
      if (_isEditing) {
        await notifier.updateProduct(widget.initialProduct!.id, payload);
      } else {
        await notifier.createProduct(payload);
      }
      if (mounted) {
        Navigator.of(context).pop();
        AppSnackbar.show(
          context,
          _isEditing
              ? 'Product "$name" updated.'
              : '${_isPhysicalProduct ? 'Product' : 'Service'} "$name" registered successfully.',
          type: SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _submitError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(productsStateProvider);
    final categories = state.categories;
    final warehouses = state.warehouses;

    final headerTitle = _isEditing
        ? (_isPhysicalProduct ? 'Edit Product' : 'Edit Service Offering')
        : (_isPhysicalProduct
            ? 'New Product Registration'
            : 'New Service Offering Registration');
    final headerSub = _isPhysicalProduct
        ? 'Enter catalog details to register product'
        : 'Enter catalog & billing details for this service';

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 620;

            return SingleChildScrollView(
              padding: EdgeInsets.all(isNarrow ? 16 : 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ─── HEADER ───
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              headerTitle,
                              style: TextStyle(
                                fontSize: isNarrow ? 17 : 20,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF064E3B),
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              headerSub,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap:
                            _isSubmitting ? null : () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            LucideIcons.x,
                            size: 16,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ─── TYPE TOGGLE PILL ───
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildTypeChip(
                            label: 'Physical Product',
                            active: _isPhysicalProduct,
                            onTap: () =>
                                setState(() => _isPhysicalProduct = true),
                          ),
                          _buildTypeChip(
                            label: 'Service Offering',
                            active: !_isPhysicalProduct,
                            onTap: () =>
                                setState(() => _isPhysicalProduct = false),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ─── ROW 1: NAME / SHORT NAME / SKU ───
                  _responsiveRow(
                    isNarrow: isNarrow,
                    children: [
                      Expanded(
                        flex: 2,
                        child: _labeledInput(
                          label: _isPhysicalProduct
                              ? 'ITEM NAME'
                              : 'SERVICE OFFERED',
                          counter: '${_nameCtrl.text.length}/70',
                          controller: _nameCtrl,
                          hint: _isPhysicalProduct
                              ? 'e.g. MacBook Pro M3'
                              : 'e.g. AC Deep Cleaning & Servicing',
                          maxLength: 70,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 1,
                        child: _labeledInput(
                          label: _isPhysicalProduct
                              ? 'SHORT DISPLAY NAME'
                              : 'SERVICE ALIAS / SHORT NAME',
                          counter: '${_shortNameCtrl.text.length}/25',
                          controller: _shortNameCtrl,
                          hint: _isPhysicalProduct
                              ? 'MacBook'
                              : 'e.g. AC Service',
                          maxLength: 25,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 1,
                        child: _labeledInput(
                          label: _isPhysicalProduct
                              ? 'SKU CODE (OPTIONAL)'
                              : 'SERVICE SAC / CODE (OPTIONAL)',
                          counter: '${_skuCtrl.text.length}/20',
                          controller: _skuCtrl,
                          hint: _isPhysicalProduct
                              ? 'e.g. MAC-M3-8'
                              : 'e.g. SRV-AC-01',
                          maxLength: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // ─── ROW 2: CATEGORY / BRAND / BARCODE + AUTO GS1 / HSN ───
                  _responsiveRow(
                    isNarrow: isNarrow,
                    children: [
                      Expanded(
                        flex: 2,
                        child: categories.isNotEmpty
                            ? _labeledDropdown<int?>(
                                label: 'CATEGORY',
                                value: categories.any(
                                  (c) => c.id == _selectedCategoryId,
                                )
                                    ? _selectedCategoryId
                                    : null,
                                hint: 'Select Category',
                                items: categories
                                    .map(
                                      (c) => DropdownMenuItem<int?>(
                                        value: c.id,
                                        child: Text(
                                          c.name,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  setState(() {
                                    _selectedCategoryId = val;
                                    final match = categories
                                        .where((c) => c.id == val)
                                        .toList();
                                    _selectedCategoryName = match.isNotEmpty
                                        ? match.first.name
                                        : '';
                                  });
                                },
                              )
                            : _labeledInput(
                                label: 'CATEGORY',
                                controller: _categoryTextCtrl,
                                hint: 'e.g. Electronics',
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: _labeledInput(
                          label: 'BRAND',
                          counter: '${_brandCtrl.text.length}/30',
                          controller: _brandCtrl,
                          hint: 'Apple',
                          maxLength: 30,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'BARCODE NUMBER',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                                Text(
                                  '${_barcodeCtrl.text.length}/20',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF16A34A),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _barcodeCtrl,
                                    maxLength: 20,
                                    buildCounter: (_,
                                            {required currentLength,
                                            required isFocused,
                                            maxLength}) =>
                                        null,
                                    style: const TextStyle(fontSize: 12.5),
                                    decoration:
                                        _inputDeco('Scan or enter barcode'),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                SizedBox(
                                  height: 40,
                                  child: OutlinedButton.icon(
                                    onPressed: _generateLocalEan13,
                                    icon: const Icon(
                                      LucideIcons.sparkles,
                                      size: 13,
                                      color: Color(0xFF15803D),
                                    ),
                                    label: const Text(
                                      'Auto GS1',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: const Color(0xFFECFDF5),
                                      side: const BorderSide(
                                        color: Color(0xFFA7F3D0),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'HSN / SAC CODE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                                Text(
                                  '${_hsnCtrl.text.length}/8',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _hsnCtrl,
                              maxLength: 8,
                              buildCounter: (_,
                                      {required currentLength,
                                      required isFocused,
                                      maxLength}) =>
                                  null,
                              onSubmitted: (_) => _lookupHsn(),
                              style: const TextStyle(fontSize: 12.5),
                              decoration: _inputDeco('9503').copyWith(
                                suffixIcon: IconButton(
                                  tooltip: 'Lookup HSN/SAC',
                                  onPressed: _isSearchingHsn ? null : _lookupHsn,
                                  icon: _isSearchingHsn
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          LucideIcons.info,
                                          size: 15,
                                          color: Color(0xFF475569),
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (_hsnError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _hsnError!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ],
                  if (_hsnResults.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: _hsnResults.take(4).map((r) {
                          return ListTile(
                            dense: true,
                            title: Text(
                              '${r.hsnCode} (${r.gstRate}% GST)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              r.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11),
                            ),
                            onTap: () {
                              setState(() {
                                _hsnCtrl.text = r.hsnCode;
                                if ([0, 5, 12, 18, 28].contains(r.gstRate)) {
                                  _gstRate = r.gstRate;
                                }
                                _hsnResults = const [];
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

                  // ─── ROW 3: PURCHASE / RETAIL / WHOLESALE / DEALER ───
                  _responsiveRow(
                    isNarrow: isNarrow,
                    children: [
                      Expanded(
                        child: _labeledInput(
                          label: 'PURCHASE COST (₹)',
                          controller: _purchaseCtrl,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _labeledInput(
                          label: 'RETAIL SELLING (₹)',
                          controller: _sellingCtrl,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _labeledInput(
                          label: 'WHOLESALE PRICE (₹)',
                          controller: _wholesaleCtrl,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _labeledInput(
                          label: 'DEALER PRICE (₹)',
                          controller: _dealerCtrl,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // ─── ROW 4: MRP / DISCOUNT % / GST RATE / TAX TYPE ───
                  _responsiveRow(
                    isNarrow: isNarrow,
                    children: [
                      Expanded(
                        child: _labeledInput(
                          label: 'MAX RETAIL PRICE (MRP)',
                          controller: _mrpCtrl,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _labeledInput(
                          label: 'DISCOUNT %',
                          controller: _discountCtrl,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _labeledDropdown<int>(
                          label: 'GST RATE (%)',
                          value: [0, 5, 12, 18, 28].contains(_gstRate)
                              ? _gstRate
                              : 18,
                          items: const [0, 5, 12, 18, 28]
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r,
                                  child: Text('$r% GST'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _gstRate = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _labeledDropdown<String>(
                          label: 'TAX TYPE',
                          value: _taxType,
                          items: const ['Tax Inclusive', 'Tax Exclusive']
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(t),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _taxType = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // ─── SECTION 5: PHYSICAL STOCK CONTROLS OR SERVICE SPECS ───
                  if (_isPhysicalProduct)
                    _buildPhysicalInventorySection(warehouses, isNarrow)
                  else
                    _buildServiceSpecsSection(isNarrow),
                  const SizedBox(height: 14),

                  // ─── SECTION 6: GROUP PRODUCT / RECIPE (BOM) ───
                  _buildBomSection(state.products, isNarrow),

                  if (_submitError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Text(
                        _submitError!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF991B1B),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),

                  // ─── FULL-WIDTH PURPLE SUBMIT BUTTON ───
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isEditing
                                  ? 'Save Changes'
                                  : (_isPhysicalProduct
                                      ? 'Register Product'
                                      : 'Register Service Offering'),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPhysicalInventorySection(
    List<ProductWarehouseOption> warehouses,
    bool isNarrow,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'INVENTORY & STOCK CONTROLS',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF064E3B),
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              InkWell(
                onTap: () => setState(() => _isUnlimited = !_isUnlimited),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _isUnlimited
                        ? const Color(0xFFECFDF5)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _isUnlimited
                          ? const Color(0xFF10B981)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '∞ Unlimited Product',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _isUnlimited
                              ? const Color(0xFF16A34A)
                              : const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          _isUnlimited ? 'ON' : 'OFF',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: _isUnlimited
                                ? Colors.white
                                : const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _responsiveRow(
            isNarrow: isNarrow,
            children: [
              Expanded(
                child: _labeledInput(
                  label: 'Opening Qty',
                  labelColor: const Color(0xFF15803D),
                  controller: _stockCtrl,
                  enabled: !_isUnlimited,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _labeledInput(
                  label: 'Minimum Qty Alert',
                  labelColor: const Color(0xFF15803D),
                  controller: _minStockCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _labeledInput(
                  label: 'Reorder Level',
                  labelColor: const Color(0xFF15803D),
                  controller: _reorderCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _labeledInput(
                  label: 'Damaged Qty',
                  labelColor: const Color(0xFFDC2626),
                  controller: _damagedCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _responsiveRow(
            isNarrow: isNarrow,
            children: [
              Expanded(
                child: _labeledInput(
                  label: 'Expired Qty',
                  labelColor: const Color(0xFFD97706),
                  controller: _expiredCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _labeledDropdown<String>(
                  label: 'Primary Unit',
                  value: _unit,
                  items: const [
                    'Pcs (Pieces)',
                    'Kg (Kilograms)',
                    'Ltr (Liters)',
                    'Box',
                    'Set',
                    'Mtr (Meters)',
                  ]
                      .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _unit = v);
                  },
                ),
              ),
              if (!isNarrow) const Expanded(flex: 2, child: SizedBox()),
            ],
          ),
          const SizedBox(height: 12),
          _responsiveRow(
            isNarrow: isNarrow,
            children: [
              Expanded(
                flex: 1,
                child: _labeledInput(
                  label: 'Batch Identifier',
                  controller: _batchCtrl,
                  hint: 'B-8902',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: warehouses.isNotEmpty
                    ? _labeledDropdown<int?>(
                        label: 'Warehouse Storage Facility',
                        value: warehouses.any(
                          (w) => w.id == _selectedWarehouseId,
                        )
                            ? _selectedWarehouseId
                            : null,
                        hint: 'GENERAL',
                        items: warehouses
                            .map(
                              (w) => DropdownMenuItem<int?>(
                                value: w.id,
                                child: Text(
                                  w.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _selectedWarehouseId = v),
                      )
                    : _labeledDropdown<String>(
                        label: 'Warehouse Storage Facility',
                        value: 'GENERAL',
                        items: const [
                          DropdownMenuItem(
                            value: 'GENERAL',
                            child: Text('GENERAL'),
                          ),
                        ],
                        onChanged: (_) {},
                      ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Storage Zone & Coordinates (Green Box)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      LucideIcons.mapPin,
                      size: 13,
                      color: Color(0xFFDC2626),
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Storage Zone & Coordinates (Warehouse Location)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF065F46),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _responsiveRow(
                  isNarrow: isNarrow,
                  children: [
                    Expanded(
                      child: _labeledInput(
                        label: 'Storage Zone',
                        labelColor: const Color(0xFF15803D),
                        controller: _zoneCtrl,
                        hint: 'Zone A',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _labeledInput(
                        label: 'Rack Location',
                        labelColor: const Color(0xFF15803D),
                        controller: _rackCtrl,
                        hint: 'Rack 4',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _labeledInput(
                        label: 'Shelf Location',
                        labelColor: const Color(0xFF15803D),
                        controller: _shelfCtrl,
                        hint: 'Shelf 2',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _labeledInput(
                        label: 'Bin Location',
                        labelColor: const Color(0xFF15803D),
                        controller: _binCtrl,
                        hint: 'Bin B1',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Expiry Applicable & Warranty Details (2-column on desktop, stacked on mobile)
          _responsiveRow(
            isNarrow: isNarrow,
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _isExpiryApplicable
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: () => setState(
                          () => _isExpiryApplicable = !_isExpiryApplicable,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 22,
                              height: 22,
                              child: Checkbox(
                                value: _isExpiryApplicable,
                                activeColor: const Color(0xFF166534),
                                onChanged: (v) => setState(
                                  () => _isExpiryApplicable = v ?? false,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Expiry Applicable / Perishable Product',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Enable for items with shelf-life (food, pharma, cosmetics).',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isExpiryApplicable) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _datePickerField(
                                label: 'MFG DATE',
                                value: _mfgDate,
                                onPick: (d) => setState(() => _mfgDate = d),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _datePickerField(
                                label: 'EXPIRY DATE *',
                                value: _expiryDate,
                                onPick: (d) => setState(() => _expiryDate = d),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Warranty Details',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _warrantyBtn('Yes', _hasWarranty, () {
                                  setState(() => _hasWarranty = true);
                                }, isYes: true),
                                _warrantyBtn('No', !_hasWarranty, () {
                                  setState(() => _hasWarranty = false);
                                }),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (_hasWarranty) ...[
                        const SizedBox(height: 12),
                        _responsiveRow(
                          isNarrow:
                              isNarrow || _warrantyPeriod != 'Custom',
                          children: [
                            Expanded(
                              child: _labeledDropdown<String>(
                                label: 'WARRANTY PERIOD *',
                                value: _warrantyPeriod,
                                items: const [
                                  '6 Months',
                                  '1 Year',
                                  '2 Years',
                                  '3 Years',
                                  '5 Years',
                                  'Custom',
                                ]
                                    .map(
                                      (w) => DropdownMenuItem(
                                        value: w,
                                        child: Text(w),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _warrantyPeriod = v);
                                  }
                                },
                              ),
                            ),
                            if (_warrantyPeriod == 'Custom') ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: _labeledInput(
                                  label: 'CUSTOM WARRANTY *',
                                  labelColor: const Color(0xFF15803D),
                                  controller: _customWarrantyCtrl,
                                  hint: 'e.g. 18 Months',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildServiceSpecsSection(bool isNarrow) {
    final unitDropdown = _labeledDropdown<String>(
      label: 'SERVICE BILLING UNIT',
      value: _unit,
      items: const [
        'Pcs (Pieces)',
        'Hrs (Hours)',
        'Visits',
        'Sessions',
        'Set',
      ].map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
      onChanged: (v) {
        if (v != null) setState(() => _unit = v);
      },
    );

    final infoBox = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: const Text(
        '💡 Service Offering: Physical warehouse inventory stock, godown storage, rack location, and product expiry are bypassed. Pricing and GST SAC invoicing remain fully active.',
        style: TextStyle(
          fontSize: 11,
          color: Color(0xFF1D4ED8),
          height: 1.4,
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.zap, size: 15, color: Color(0xFF1D4ED8)),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Service Offering & Billing Specifications',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E40AF),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isNarrow) ...[
            unitDropdown,
            const SizedBox(height: 10),
            infoBox,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(flex: 2, child: unitDropdown),
                const SizedBox(width: 14),
                Expanded(flex: 3, child: infoBox),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildBomSection(List<ProductModel> products, bool isNarrow) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  LucideIcons.layers,
                  size: 16,
                  color: Color(0xFF475569),
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Group Product / Recipe (BOM)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      'Assemble or produce this item from raw materials. Deducts raw materials stock upon sale.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _isBomEnabled,
                activeColor: const Color(0xFF166534),
                onChanged: (v) => setState(() => _isBomEnabled = v),
              ),
            ],
          ),
          if (_isBomEnabled) ...[
            const SizedBox(height: 14),
            _responsiveRow(
              isNarrow: isNarrow,
              children: [
                Expanded(
                  flex: 3,
                  child: _labeledDropdown<String?>(
                    label: 'SELECT RAW MATERIAL / INGREDIENT',
                    value: products.any((p) => p.id == _selectedBomProductId)
                        ? _selectedBomProductId
                        : null,
                    hint: '-- Choose Product / Material --',
                    items: products
                        .map(
                          (p) => DropdownMenuItem<String?>(
                            value: p.id,
                            child: Text(
                              p.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _selectedBomProductId = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 1,
                  child: _labeledInput(
                    label: 'REQUIRED QTY',
                    controller: _bomQtyCtrl,
                    hint: 'e.g. 2',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 1,
                  child: _labeledDropdown<String>(
                    label: 'UNIT',
                    value: _bomUnit,
                    items: const ['PCS', 'KG', 'LTR', 'BOX', 'MTR']
                        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _bomUnit = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Padding(
                  padding: EdgeInsets.only(top: isNarrow ? 0 : 18),
                  child: SizedBox(
                    height: 40,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        if (_selectedBomProductId == null) return;
                        final match = products
                            .where((p) => p.id == _selectedBomProductId)
                            .toList();
                        if (match.isEmpty) return;
                        final qty =
                            double.tryParse(_bomQtyCtrl.text.trim()) ?? 1.0;
                        setState(() {
                          _bomItems.add(
                            _BomItem(
                              productId: match.first.id,
                              productName: match.first.name,
                              qty: qty > 0 ? qty : 1.0,
                              unit: _bomUnit,
                            ),
                          );
                          _bomQtyCtrl.clear();
                        });
                      },
                      icon: const Icon(LucideIcons.plus, size: 14),
                      label: const Text(
                        'Add Material',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF15803D),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAFA),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: _bomItems.isEmpty
                  ? const Center(
                      child: Text(
                        'No raw materials linked yet. Choose an ingredient above and click Add Material.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < _bomItems.length; i++)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${_bomItems[i].productName} — ${_bomItems[i].qty} ${_bomItems[i].unit}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  LucideIcons.trash2,
                                  size: 14,
                                  color: Color(0xFFDC2626),
                                ),
                                onPressed: () =>
                                    setState(() => _bomItems.removeAt(i)),
                              ),
                            ],
                          ),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTypeChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF064E3B) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  String _fmtIsoDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _fmtDisplayDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final m = d.month.toString().padLeft(2, '0');
    final y = d.year.toString().padLeft(4, '0');
    return '$day/$m/$y';
  }

  Widget _datePickerField({
    required String label,
    required DateTime? value,
    required ValueChanged<DateTime> onPick,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Color(0xFF15803D),
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 5),
        InkWell(
          onTap: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              initialDate: value ?? now,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (picked != null) onPick(picked);
          },
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    value != null ? _fmtDisplayDate(value) : 'dd/mm/yyyy',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: value != null
                          ? const Color(0xFF0F172A)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  LucideIcons.calendar,
                  size: 14,
                  color: Color(0xFF475569),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _warrantyBtn(
    String label,
    bool active,
    VoidCallback onTap, {
    bool isYes = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? (isYes ? const Color(0xFF166534) : const Color(0xFF64748B))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _responsiveRow({
    required bool isNarrow,
    required List<Widget> children,
  }) {
    if (!isNarrow) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final child in children)
          if (child is SizedBox)
            const SizedBox(height: 10)
          else if (child is Expanded)
            child.child
          else
            child,
      ],
    );
  }

  Widget _labeledInput({
    required String label,
    required TextEditingController controller,
    String? counter,
    String? hint,
    Color labelColor = const Color(0xFF475569),
    TextInputType? keyboardType,
    int? maxLength,
    bool enabled = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: labelColor,
                ),
              ),
            ),
            if (counter != null) ...[
              const SizedBox(width: 4),
              Text(
                counter,
                style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          maxLength: maxLength,
          buildCounter:
              (_, {required currentLength, required isFocused, maxLength}) =>
                  null,
          style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
          decoration: _inputDeco(hint ?? ''),
        ),
      ],
    );
  }

  Widget _labeledDropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    String? hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<T>(
          value: value,
          isExpanded: true,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
          decoration: _inputDeco(hint ?? ''),
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }

  InputDecoration _inputDeco(String hint) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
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
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF064E3B), width: 1.2),
      ),
    );
  }
}

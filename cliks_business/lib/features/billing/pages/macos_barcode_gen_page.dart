import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../data/account_provider.dart';
import '../../navigation/widgets/macos_showroom_menu_card.dart';
import '../../../widgets/app_ui_kit.dart';
import '../barcode/models/barcode_models.dart';
import '../barcode/providers/barcode_state_provider.dart';
import '../barcode/services/barcode_api_service.dart';
import '../widgets/barcode_canvas_widgets.dart';

class MacOsBarcodeGenPage extends ConsumerStatefulWidget {
  const MacOsBarcodeGenPage({super.key});

  @override
  ConsumerState<MacOsBarcodeGenPage> createState() =>
      _MacOsBarcodeGenPageState();
}

class _MacOsBarcodeGenPageState extends ConsumerState<MacOsBarcodeGenPage> {
  final GlobalKey _canvasBoundaryKey = GlobalKey();
  final GlobalKey _topSectionKey = GlobalKey();
  final GlobalKey _leftColumnKey = GlobalKey();
  final GlobalKey _rightColumnKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  // Preset layouts
  bool _showCustomTemplate = true;
  int _selectedPresetIndex = 0;

  static const List<Map<String, dynamic>> _allPresets = [
    {
      'id': 'standard',
      'title': 'Standard Retail Label',
      'subtitle':
          'Balanced product label with header, multi-field grid, barcode & price tag',
      'icon': LucideIcons.layoutGrid,
    },
    {
      'id': 'logistics',
      'title': 'Logistics & Asset Badge',
      'subtitle':
          'Bold SKU header, prominent barcode, and 2-column specifications table',
      'icon': LucideIcons.box,
    },
    {
      'id': 'qr_spec',
      'title': 'QR Code Spec Tag',
      'subtitle':
          'Side-by-side high density QR code with comprehensive custom attributes list',
      'icon': LucideIcons.qrCode,
    },
    {
      'id': 'compact_price',
      'title': 'Compact Price Sticker',
      'subtitle':
          'Clean minimal sticker focused on product title, barcode and price tag',
      'icon': LucideIcons.tag,
    },
    {
      'id': 'jewelry',
      'title': 'Jewelry & Small Item Tag',
      'subtitle':
          'Ultra-compact dual column format ideal for small items, rings and accessories',
      'icon': LucideIcons.sparkles,
    },
    {
      'id': 'custom',
      'title': 'Custom Template',
      'subtitle':
          'Fully personalized layout with store logo, custom badge, border & discount styling',
      'icon': LucideIcons.palette,
    },
  ];

  List<Map<String, dynamic>> get _visiblePresets => _showCustomTemplate
      ? _allPresets
      : _allPresets.where((p) => p['id'] != 'custom').toList();

  // Data Input & Format
  String _generationFormat = 'Code 128 (Standard)';
  static const List<String> _formatOptions = [
    'Code 128 (Standard)',
    'QR Code',
    'EAN-13',
    'EAN-8',
    'UPC-A',
    'Code 39',
  ];

  final TextEditingController _codeValueController = TextEditingController();
  bool _showCodeValueText = true;
  bool _encodePayload = false;

  // Label Print Info & Pricing (API-driven product selection)
  bool _showProductDropdown = false;
  bool _filterByTitleInput = false;
  final TextEditingController _productTitleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _originalMrpController = TextEditingController();

  // Brand Store Logo & Quality Badge
  String? _uploadedLogoName;
  Uint8List? _uploadedLogoBytes;
  String _selectedBadge = 'None';
  static const List<String> _badgeOptions = [
    'None',
    'Made in India 🇮🇳',
    '100% Cotton 👕',
    'Premium Quality ⭐',
    'Eco Friendly 🌱',
    'Certified Safe 🛡️',
    'Best Seller 🔥',
  ];

  // Custom Keys & Values (0 / 25)
  bool _isGridView = true;
  final List<BarcodeCustomFieldItem> _customFields = [];
  final List<TextEditingController> _keyControllers = [];
  final List<TextEditingController> _valueControllers = [];

  static const List<String> _quickAddKeys = [
    'Exp Date',
    'Weight',
    'Batch No',
    'Material',
    'Serial No',
    'MRP',
    'Mfg Date',
    'Origin',
  ];

  // Dimensions & Custom Canvas Styling
  double _widthScale = 2.0;
  double _heightPx = 90.0;
  bool _heightLocked = true;
  double _fontSize = 15.0;

  Color _barColor = const Color(0xFF000000);
  late final TextEditingController _barHexController;
  Color _bgTintColor = const Color(0xFFFFFFFF);
  late final TextEditingController _bgHexController;

  String _barcodePlacement = 'Center'; // Top | Center | Bottom | Split (Side)
  String _graphicAlignment = 'Center'; // Left | Center | Right
  String _printPlacement = 'Thermal Roll (0-Margin)';

  // Bulk CSV Batch Rows
  final List<Map<String, String>> _csvBatchRows = [];

  @override
  void initState() {
    super.initState();
    _barHexController = TextEditingController(text: '#000000');
    _bgHexController = TextEditingController(text: '#ffffff');

    for (final c in [
      _codeValueController,
      _productTitleController,
      _descriptionController,
      _priceController,
      _originalMrpController,
    ]) {
      c.addListener(_onInputChanged);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(barcodeStateProvider.notifier).loadProducts();
      }
    });
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  void _clearProductInputs() {
    _codeValueController.clear();
    _productTitleController.clear();
    _descriptionController.clear();
    _priceController.clear();
    _originalMrpController.clear();
    _showProductDropdown = false;
    _filterByTitleInput = false;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _codeValueController.dispose();
    _productTitleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _originalMrpController.dispose();
    _barHexController.dispose();
    _bgHexController.dispose();
    for (final c in _keyControllers) {
      c.dispose();
    }
    for (final c in _valueControllers) {
      c.dispose();
    }
    super.dispose();
  }

  String _formatShortCode() {
    switch (_generationFormat) {
      case 'QR Code':
        return 'QRCODE';
      case 'EAN-13':
        return 'EAN13';
      case 'EAN-8':
        return 'EAN8';
      case 'UPC-A':
        return 'UPCA';
      case 'Code 39':
        return 'CODE39';
      default:
        return 'CODE128';
    }
  }

  String _calculateDiscount() {
    final mrp = double.tryParse(_originalMrpController.text.trim()) ?? 0.0;
    final offer = double.tryParse(_priceController.text.trim()) ?? 0.0;
    if (mrp > 0 && offer > 0 && offer < mrp) {
      final pct = ((mrp - offer) / mrp * 100).round();
      return '$pct% OFF';
    }
    return '';
  }

  String _buildEncodedPayload() {
    final code = _codeValueController.text.trim();
    if (!_encodePayload || code.isEmpty) return code;
    final attrs = <String, String>{};
    for (final f in _customFields) {
      if (f.keyName.trim().isNotEmpty) {
        attrs[f.keyName.trim()] = f.value.trim();
      }
    }
    return jsonEncode({
      'sku': code,
      if (_productTitleController.text.trim().isNotEmpty)
        'title': _productTitleController.text.trim(),
      if (_priceController.text.trim().isNotEmpty)
        'price': _priceController.text.trim(),
      if (_originalMrpController.text.trim().isNotEmpty)
        'mrp': _originalMrpController.text.trim(),
      if (attrs.isNotEmpty) 'attrs': attrs,
    });
  }

  double _contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final bright = math.max(l1, l2);
    final dark = math.min(l1, l2);
    return (bright + 0.05) / (dark + 0.05);
  }

  void _applyTheme(Color bar, String barHex, Color bg, String bgHex) {
    setState(() {
      _barColor = bar;
      _barHexController.text = barHex;
      _bgTintColor = bg;
      _bgHexController.text = bgHex;
    });
  }

  Color? _parseHexColor(String input) {
    var clean = input.trim().replaceAll('#', '');
    if (clean.length == 3) {
      clean = clean.split('').map((c) => '$c$c').join();
    }
    if (clean.length == 6) {
      final val = int.tryParse('FF$clean', radix: 16);
      if (val != null) return Color(val);
    }
    return null;
  }

  void _loadProductIntoCanvas(BarcodeProductModel p) {
    ref.read(barcodeStateProvider.notifier).selectProduct(p);
    setState(() {
      _showProductDropdown = false;
      _filterByTitleInput = false;
      _codeValueController.text = p.barcode;
      _productTitleController.text = p.name;
      _descriptionController.clear();
      _priceController.text = p.sellingPrice != null
          ? (p.sellingPrice! % 1 == 0
              ? p.sellingPrice!.toStringAsFixed(0)
              : p.sellingPrice!.toStringAsFixed(2))
          : '';
      _originalMrpController.text = p.mrp != null
          ? (p.mrp! % 1 == 0
              ? p.mrp!.toStringAsFixed(0)
              : p.mrp!.toStringAsFixed(2))
          : '';
    });
  }

  String? _validateCodeForFormat(String rawCode, String format) {
    final code = rawCode.trim();
    if (code.isEmpty) return null;
    switch (format) {
      case 'EAN-13':
        if (!RegExp(r'^\d{12,13}$').hasMatch(code)) {
          return 'EAN-13 requires 12 or 13 numeric digits.';
        }
        return null;
      case 'EAN-8':
        if (!RegExp(r'^\d{7,8}$').hasMatch(code)) {
          return 'EAN-8 requires 7 or 8 numeric digits.';
        }
        return null;
      case 'UPC-A':
        if (!RegExp(r'^\d{11,12}$').hasMatch(code)) {
          return 'UPC-A requires 11 or 12 numeric digits.';
        }
        return null;
      case 'Code 39':
        if (!RegExp(r'^[A-Z0-9\-\.\ \$\/\+\%]+$').hasMatch(code.toUpperCase())) {
          return 'Code 39 supports A-Z, 0-9, space, and - . \$ / + %.';
        }
        return null;
      case 'QR Code':
        return null;
      default: // Code 128 (Standard)
        if (_encodePayload && code.length > 40) {
          return 'Linear Code 128 cannot encode long JSON metadata; switch to QR Code for full payload.';
        }
        return null;
    }
  }

  Future<void> _autoAssignAllBarcodes() async {
    final state = ref.read(barcodeStateProvider);
    if (state.isBackfilling) return;

    final missingCount = state.missingBarcodeCount;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(LucideIcons.sparkles, size: 18, color: Color(0xFF15803D)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Auto-Assign Missing Barcodes',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(
          'Assign missing barcodes to products in "${state.branchScope}" for the current account?\n\n'
          'Detected products without a barcode in loaded catalog: $missingCount.',
          style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
            ),
            child: const Text('Assign Barcodes'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final result = await ref
          .read(barcodeStateProvider.notifier)
          .backfillMissingBarcodes();
      if (!mounted) return;
      final refreshedSelected = ref.read(barcodeStateProvider).selectedProduct;
      if (refreshedSelected != null && refreshedSelected.hasAssignedBarcode) {
        _codeValueController.text = refreshedSelected.barcode;
      }
      AppSnackbar.show(
        context,
        'Barcode backfill completed successfully. ${result.updatedCount} products updated.',
        type: SnackType.success,
      );
    } on BarcodeApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Failed to assign barcodes: $e',
        type: SnackType.error,
      );
    }
  }

  Future<void> _handleSaveBarcode(BarcodeState barcodeState) async {
    final selected = barcodeState.selectedProduct;
    if (selected == null) {
      AppSnackbar.show(
        context,
        'Select a product first before saving a barcode.',
        type: SnackType.warning,
      );
      return;
    }
    final code = _codeValueController.text.trim();
    if (code.isEmpty) {
      AppSnackbar.show(
        context,
        'Enter a barcode value before saving.',
        type: SnackType.warning,
      );
      return;
    }
    try {
      final result = await ref
          .read(barcodeStateProvider.notifier)
          .saveBarcode(productId: selected.id, barcode: code);
      if (!mounted) return;
      AppSnackbar.show(
        context,
        result.message,
        type: SnackType.success,
      );
    } on BarcodeApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(context, e.message, type: SnackType.error);
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Failed to save barcode: $e',
        type: SnackType.error,
      );
    }
  }

  void _addCustomField([String initialKey = '', String initialValue = '']) {
    if (_customFields.length >= 25) {
      AppSnackbar.show(
        context,
        'Maximum of 25 custom keys reached.',
        type: SnackType.warning,
      );
      return;
    }
    if (initialKey.isNotEmpty &&
        _customFields.any(
          (f) => f.keyName.trim().toLowerCase() == initialKey.toLowerCase(),
        )) {
      AppSnackbar.show(
        context,
        '$initialKey is already assigned.',
        type: SnackType.info,
      );
      return;
    }
    final kCtrl = TextEditingController(text: initialKey);
    final vCtrl = TextEditingController(text: initialValue);
    final item = BarcodeCustomFieldItem(
      keyName: initialKey,
      value: initialValue,
    );
    kCtrl.addListener(() {
      item.keyName = kCtrl.text;
      if (mounted) setState(() {});
    });
    vCtrl.addListener(() {
      item.value = vCtrl.text;
      if (mounted) setState(() {});
    });
    setState(() {
      _customFields.add(item);
      _keyControllers.add(kCtrl);
      _valueControllers.add(vCtrl);
    });
  }

  void _removeCustomField(int index) {
    setState(() {
      _keyControllers[index].dispose();
      _valueControllers[index].dispose();
      _keyControllers.removeAt(index);
      _valueControllers.removeAt(index);
      _customFields.removeAt(index);
    });
  }

  Future<void> _pickLogoFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      Uint8List? bytes = file.bytes;
      if (bytes == null && file.path != null) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (!mounted) return;
      setState(() {
        _uploadedLogoName = file.name;
        _uploadedLogoBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Unable to select logo image: $e',
        type: SnackType.error,
      );
    }
  }

  Future<void> _downloadPng() async {
    if (_codeValueController.text.trim().isEmpty) {
      AppSnackbar.show(
        context,
        'Enter a Code Value (SKU / ID) before downloading PNG.',
        type: SnackType.warning,
      );
      return;
    }
    try {
      final boundary = _canvasBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        AppSnackbar.show(
          context,
          'Canvas not ready yet.',
          type: SnackType.info,
        );
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final pngBytes = byteData.buffer.asUint8List();

      final safeTitle = _productTitleController.text
          .trim()
          .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      final safeCode = _codeValueController.text
          .trim()
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '-');
      final parts = [
        if (safeTitle.isNotEmpty) safeTitle,
        if (safeCode.isNotEmpty) safeCode else 'Barcode',
      ].join('-');
      final fileName = '$parts.png';

      String? savedPath;
      try {
        savedPath = await FilePicker.saveFile(
          dialogTitle: 'Save Barcode Label PNG',
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: const ['png'],
        );
      } catch (_) {}

      if (savedPath != null && savedPath.isNotEmpty) {
        await File(savedPath).writeAsBytes(pngBytes);
      } else {
        final fallbackFile = File('${Directory.systemTemp.path}/$fileName');
        await fallbackFile.writeAsBytes(pngBytes);
        savedPath = fallbackFile.path;
      }

      if (!mounted) return;
      AppSnackbar.show(
        context,
        'Saved high-res PNG (${pngBytes.length ~/ 1024} KB) to $savedPath',
        type: SnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.show(
        context,
        'PNG export error: $e',
        type: SnackType.error,
      );
    }
  }

  void _showCsvUploadDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540, maxHeight: 520),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              LucideIcons.fileSpreadsheet,
                              size: 18,
                              color: Color(0xFF15803D),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Bulk CSV / Excel Barcode Generation',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Upload spreadsheet with hundreds of products to generate all labels in one click',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(
                              LucideIcons.x,
                              size: 18,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              const sampleCsv =
                                  'Title,SKU,Price,MRP,Description\n'
                                  'Premium Cotton Shirt,CLKS-1001-PROD,999.00,1299.00,Size: L | Color: Navy\n'
                                  'Denim Jeans Slim Fit,CLKS-1002-DENIM,1499.00,1999.00,Waist: 32 | Color: Indigo\n'
                                  'Organic Green Tea 250g,CLKS-1005-BEV,349.00,450.00,Pure Assam Blend\n';
                              await Clipboard.setData(
                                const ClipboardData(text: sampleCsv),
                              );
                              if (!ctx.mounted) return;
                              AppSnackbar.show(
                                ctx,
                                'Sample CSV template copied to clipboard.',
                                type: SnackType.success,
                              );
                            },
                            icon: const Icon(
                              LucideIcons.download,
                              size: 14,
                              color: Color(0xFF334155),
                            ),
                            label: const Text(
                              'Download Sample CSV Template',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () async {
                              try {
                                final res = await FilePicker.pickFiles(
                                  type: FileType.custom,
                                  allowedExtensions: const ['csv', 'txt'],
                                  withData: true,
                                );
                                if (res == null || res.files.isEmpty) return;
                                final picked = res.files.first;
                                final rawBytes = picked.bytes ??
                                    (picked.path != null
                                        ? await File(picked.path!).readAsBytes()
                                        : null);
                                if (rawBytes == null) return;
                                final parsed = _parseCsvRows(
                                  utf8.decode(rawBytes, allowMalformed: true),
                                );
                                setState(() {
                                  _csvBatchRows
                                    ..clear()
                                    ..addAll(parsed);
                                });
                                setDialogState(() {});
                              } catch (e) {
                                if (!ctx.mounted) return;
                                AppSnackbar.show(
                                  ctx,
                                  'CSV parse error: $e',
                                  type: SnackType.error,
                                );
                              }
                            },
                            icon: const Icon(
                              LucideIcons.upload,
                              size: 14,
                              color: Colors.white,
                            ),
                            label: const Text(
                              'Choose & Upload CSV Spreadsheet',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF14532D),
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: const Text(
                          'Client-side batch preview/print only — CSV rows are not imported into server inventory.',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: _csvBatchRows.isEmpty
                            ? SingleChildScrollView(
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 22,
                                  ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFCBD5E1),
                                  ),
                                ),
                                child: const Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.fileText,
                                      size: 28,
                                      color: Color(0xFF94A3B8),
                                    ),
                                    SizedBox(height: 10),
                                    Text(
                                      'No CSV File Uploaded Yet',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Upload a spreadsheet containing Title, SKU, Price, MRP to generate batch barcodes.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            : ListView.separated(
                                shrinkWrap: true,
                                itemCount: _csvBatchRows.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, i) {
                                  final row = _csvBatchRows[i];
                                  return ListTile(
                                    dense: true,
                                    title: Text(
                                      row['title'] ?? 'Untitled',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    subtitle: Text(
                                      'SKU: ${row['sku']} • ₹${row['offer']} (MRP ₹${row['mrp']})',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    trailing: TextButton(
                                      onPressed: () {
                                        ref
                                            .read(barcodeStateProvider.notifier)
                                            .selectProduct(null);
                                        setState(() {
                                          _codeValueController.text =
                                              row['sku'] ?? '';
                                          _productTitleController.text =
                                              row['title'] ?? '';
                                          _descriptionController.text =
                                              row['desc'] ?? '';
                                          _priceController.text =
                                              row['offer'] ?? '';
                                          _originalMrpController.text =
                                              row['mrp'] ?? '';
                                        });
                                        Navigator.pop(ctx);
                                      },
                                      child: const Text('Load'),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<Map<String, String>> _parseCsvRows(String content) {
    final lines = const LineSplitter()
        .convert(content)
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return [];
    final rows = <Map<String, String>>[];
    final startIdx =
        lines.first.toLowerCase().contains('title') ||
                lines.first.toLowerCase().contains('sku')
            ? 1
            : 0;
    final seenCodes = <String>{};
    for (var i = startIdx; i < lines.length; i++) {
      final cols = lines[i].split(',').map((c) => c.trim()).toList();
      if (cols.isEmpty) continue;
      final title = cols.isNotEmpty ? cols[0] : '';
      final code = cols.length > 1 ? cols[1] : '';
      final isDuplicate = code.isNotEmpty && !seenCodes.add(code.toLowerCase());
      final formatErr = _validateCodeForFormat(code, _generationFormat);
      final warnings = [
        if (title.isEmpty) 'Missing title',
        if (code.isEmpty) 'Missing code',
        if (isDuplicate) 'Duplicate code',
        ?formatErr,
      ];
      rows.add({
        'title': title,
        'sku': code,
        'offer': cols.length > 2 ? cols[2] : '',
        'mrp': cols.length > 3 ? cols[3] : '',
        'desc': cols.length > 4 ? cols[4] : '',
        if (warnings.isNotEmpty) 'warning': warnings.join(' • '),
      });
    }
    return rows;
  }

  void _showPrintViewModal() {
    final activePreset = _visiblePresets[
        _selectedPresetIndex.clamp(0, _visiblePresets.length - 1)];
    final presetId = activePreset['id'] as String;
    final itemsToPrint = _csvBatchRows.isNotEmpty
        ? _csvBatchRows
        : [
            {
              'sku': _codeValueController.text.trim(),
              'title': _productTitleController.text.trim(),
              'desc': _descriptionController.text.trim(),
              'offer': _priceController.text.trim(),
              'mrp': _originalMrpController.text.trim(),
            }
          ];

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740, maxHeight: 620),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.printer,
                      size: 18,
                      color: Color(0xFF166534),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Print View — $_printPlacement (${itemsToPrint.length} label${itemsToPrint.length == 1 ? '' : 's'})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(LucideIcons.x, size: 18),
                    ),
                  ],
                ),
                const Divider(height: 20),
                Expanded(
                  child: SingleChildScrollView(
                    child: _printPlacement == 'A4 Sheet Grid'
                        ? Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: List.generate(
                              itemsToPrint.length == 1 ? 4 : itemsToPrint.length,
                              (idx) {
                                final item = itemsToPrint[idx % itemsToPrint.length];
                                return SizedBox(
                                  width: 210,
                                  child: BarcodeLabelCanvasCard(
                                    presetId: presetId,
                                    generationFormat: _generationFormat,
                                    codeValue: item['sku'] ?? '',
                                    encodedPayload: item['sku'] ?? '',
                                    showCodeValueText: _showCodeValueText,
                                    productTitle: item['title'] ?? '',
                                    description: item['desc'] ?? '',
                                    offerPrice: item['offer'] ?? '',
                                    originalMrp: item['mrp'] ?? '',
                                    discountLabel: _calculateDiscount(),
                                    logoBytes: _uploadedLogoBytes,
                                    selectedBadge: _selectedBadge,
                                    customFields: _customFields,
                                    isGridView: _isGridView,
                                    widthScale: _widthScale,
                                    heightPx: _heightPx,
                                    fontSize: _fontSize,
                                    barColor: _barColor,
                                    bgTintColor: _bgTintColor,
                                    barcodePlacement: _barcodePlacement,
                                    graphicAlignment: _graphicAlignment,
                                    compactScale: true,
                                  ),
                                );
                              },
                            ),
                          )
                        : Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    _printPlacement == 'Thermal Roll (0-Margin)'
                                        ? 320
                                        : 420,
                              ),
                              child: BarcodeLabelCanvasCard(
                                presetId: presetId,
                                generationFormat: _generationFormat,
                                codeValue: _codeValueController.text.trim(),
                                encodedPayload: _buildEncodedPayload(),
                                showCodeValueText: _showCodeValueText,
                                productTitle: _productTitleController.text.trim(),
                                description: _descriptionController.text.trim(),
                                offerPrice: _priceController.text.trim(),
                                originalMrp: _originalMrpController.text.trim(),
                                discountLabel: _calculateDiscount(),
                                logoBytes: _uploadedLogoBytes,
                                selectedBadge: _selectedBadge,
                                customFields: _customFields,
                                isGridView: _isGridView,
                                widthScale: _widthScale,
                                heightPx: _heightPx,
                                fontSize: _fontSize,
                                barColor: _barColor,
                                bgTintColor: _bgTintColor,
                                barcodePlacement: _barcodePlacement,
                                graphicAlignment: _graphicAlignment,
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _downloadPng();
                      },
                      icon: const Icon(LucideIcons.download, size: 14),
                      label: const Text('Export Label PNG'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF14532D),
                        foregroundColor: Colors.white,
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

  void _showColorPickerModal(bool isBackground) {
    final palette = isBackground
        ? [
            {'hex': '#ffffff', 'color': Colors.white, 'name': 'Pure White'},
            {'hex': '#f8fafc', 'color': const Color(0xFFF8FAFC), 'name': 'Cool Slate'},
            {'hex': '#f0fdf4', 'color': const Color(0xFFF0FDF4), 'name': 'Mint Tint'},
            {'hex': '#fefce8', 'color': const Color(0xFFFEFCE8), 'name': 'Soft Cream'},
            {'hex': '#eff6ff', 'color': const Color(0xFFEFF6FF), 'name': 'Ice Blue'},
          ]
        : [
            {'hex': '#000000', 'color': Colors.black, 'name': 'Pure Black'},
            {'hex': '#0f172a', 'color': const Color(0xFF0F172A), 'name': 'Thermal Slate'},
            {'hex': '#14532d', 'color': const Color(0xFF14532D), 'name': 'Forest Eco'},
            {'hex': '#1e3a8a', 'color': const Color(0xFF1E3A8A), 'name': 'Corporate Navy'},
            {'hex': '#7f1d1d', 'color': const Color(0xFF7F1D1D), 'name': 'Deep Crimson'},
          ];

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isBackground ? 'Select Background Tint' : 'Select Bar / QR Color',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: palette.map((p) {
                    final color = p['color'] as Color;
                    final hex = p['hex'] as String;
                    return InkWell(
                      onTap: () {
                        setState(() {
                          if (isBackground) {
                            _bgTintColor = color;
                            _bgHexController.text = hex;
                          } else {
                            _barColor = color;
                            _barHexController.text = hex;
                          }
                        });
                        Navigator.pop(ctx);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: const Color(0xFFCBD5E1)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              p['name'] as String,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      activeAccountProvider.select((a) => a.email.trim().toLowerCase()),
      (prev, next) {
        if (prev != next) {
          final branch = ref.read(selectedShowroomScopeProvider);
          ref.read(barcodeStateProvider.notifier).resetForContext(
                accountKey: next,
                branchScope: branch,
              );
          _clearProductInputs();
          ref.read(barcodeStateProvider.notifier).loadProducts();
        }
      },
    );

    ref.listen<String>(selectedShowroomScopeProvider, (prev, next) {
      if (prev != next) {
        final email =
            ref.read(activeAccountProvider).email.trim().toLowerCase();
        ref.read(barcodeStateProvider.notifier).resetForContext(
              accountKey: email,
              branchScope: next,
            );
        _clearProductInputs();
        ref.read(barcodeStateProvider.notifier).loadProducts();
      }
    });

    final barcodeState = ref.watch(barcodeStateProvider);
    final visiblePresets = _visiblePresets;
    if (_selectedPresetIndex >= visiblePresets.length) {
      _selectedPresetIndex = 0;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 960;
          final isCompact = constraints.maxWidth < 560;
          final hPad = isCompact ? 14.0 : 24.0;

          return SingleChildScrollView(
            controller: _scrollController,
            padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  key: _topSectionKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTopHeader(isCompact, barcodeState),
                    const SizedBox(height: 18),
                    _buildPresetLayoutCard(visiblePresets),
                  ],
                ),
                const SizedBox(height: 18),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 63,
                        child: KeyedSubtree(
                          key: _leftColumnKey,
                          child: _buildLeftConfigurationColumn(barcodeState),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 37,
                        child: AnimatedBuilder(
                          animation: _scrollController,
                          builder: (context, child) {
                            double dy = 0.0;
                            if (_scrollController.hasClients &&
                                _scrollController.offset > 0) {
                              final topBox = _topSectionKey.currentContext
                                  ?.findRenderObject() as RenderBox?;
                              final leftBox = _leftColumnKey.currentContext
                                  ?.findRenderObject() as RenderBox?;
                              final rightBox = _rightColumnKey.currentContext
                                  ?.findRenderObject() as RenderBox?;
                              if (topBox != null &&
                                  topBox.hasSize &&
                                  leftBox != null &&
                                  leftBox.hasSize &&
                                  rightBox != null &&
                                  rightBox.hasSize) {
                                final topHeight = topBox.size.height;
                                final leftHeight = leftBox.size.height;
                                final rightHeight = rightBox.size.height;
                                final stickyStart = topHeight + 18.0;
                                final rawShift =
                                    _scrollController.offset - stickyStart + 16.0;
                                final maxShift =
                                    math.max(0.0, leftHeight - rightHeight);
                                dy = rawShift.clamp(0.0, maxShift);
                              }
                            }
                            return Transform.translate(
                              offset: Offset(0, dy),
                              child: child,
                            );
                          },
                          child: KeyedSubtree(
                            key: _rightColumnKey,
                            child: _buildRightLiveCanvasColumn(visiblePresets),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildRightLiveCanvasColumn(visiblePresets),
                      const SizedBox(height: 18),
                      _buildLeftConfigurationColumn(barcodeState),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── 1. Top Header & Action Buttons ─────────────────────────────────────────

  Widget _buildTopHeader(bool isCompact, BarcodeState barcodeState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Barcode Generator',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Generate high-resolution product labels, QR codes & multi-attribute tags instantly.',
          style: TextStyle(
            fontSize: 13,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: barcodeState.isBackfilling ? null : _autoAssignAllBarcodes,
              icon: barcodeState.isBackfilling
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF15803D),
                      ),
                    )
                  : const Icon(
                      LucideIcons.sparkles,
                      size: 14,
                      color: Color(0xFF15803D),
                    ),
              label: Text(
                barcodeState.isBackfilling
                    ? 'Assigning Barcodes...'
                    : 'Auto-Assign All Barcodes',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF15803D),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: const Color(0xFFF0FDF4),
                side: const BorderSide(color: Color(0xFF16A34A), width: 1.1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _showCsvUploadDialog,
              icon: const Icon(
                LucideIcons.fileSpreadsheet,
                size: 14,
                color: Color(0xFF15803D),
              ),
              label: Text(
                'Bulk CSV Upload (${_csvBatchRows.length})',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF15803D),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFF16A34A), width: 1.1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: barcodeState.isSavingBarcode
                  ? null
                  : () => _handleSaveBarcode(barcodeState),
              icon: barcodeState.isSavingBarcode
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF2563EB),
                      ),
                    )
                  : const Icon(
                      LucideIcons.save,
                      size: 14,
                      color: Color(0xFF2563EB),
                    ),
              label: Text(
                barcodeState.isSavingBarcode ? 'Saving...' : 'Save Barcode',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2563EB),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: const Color(0xFFEFF6FF),
                side: const BorderSide(color: Color(0xFF3B82F6), width: 1.1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _showPrintViewModal,
              icon: const Icon(
                LucideIcons.printer,
                size: 14,
                color: Color(0xFF334155),
              ),
              label: const Text(
                'Print View',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: _downloadPng,
              icon: const Icon(
                LucideIcons.download,
                size: 14,
                color: Colors.white,
              ),
              label: const Text(
                'Download PNG',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF14532D),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── 2. Select Canvas Label Preset Layout ───────────────────────────────────

  Widget _buildPresetLayoutCard(List<Map<String, dynamic>> presets) {
    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.layoutTemplate,
                    size: 16,
                    color: Color(0xFF15803D),
                  ),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Select Canvas Label Preset Layout',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  InkWell(
                    onTap: () {
                      setState(() {
                        _showCustomTemplate = !_showCustomTemplate;
                        _selectedPresetIndex = 0;
                      });
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _showCustomTemplate
                            ? const Color(0xFFFEF2F2)
                            : const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _showCustomTemplate
                              ? const Color(0xFFFECACA)
                              : const Color(0xFFBBF7D0),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _showCustomTemplate
                                ? LucideIcons.x
                                : LucideIcons.plus,
                            size: 12,
                            color: _showCustomTemplate
                                ? const Color(0xFFDC2626)
                                : const Color(0xFF15803D),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _showCustomTemplate
                                ? 'Remove Custom Template'
                                : 'Restore Custom Template',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _showCustomTemplate
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFF15803D),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFD1FAE5)),
                    ),
                    child: Text(
                      '${presets.length} Canvas Templates Available',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 1020
                  ? 5
                  : w >= 680
                      ? 3
                      : w >= 420
                          ? 2
                          : 1;
              const spacing = 12.0;
              final cardWidth = (w - spacing * (cols - 1)) / cols;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: List.generate(presets.length, (i) {
                  final p = presets[i];
                  final isSelected = i == _selectedPresetIndex;
                  final isCustom = p['id'] == 'custom';

                  return SizedBox(
                    width: cardWidth,
                    child: InkWell(
                      onTap: () => setState(() => _selectedPresetIndex = i),
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFF0FDF4)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF166534)
                                : const Color(0xFFE2E8F0),
                            width: isSelected ? 1.6 : 1.0,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFF166534)
                                        : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    p['icon'] as IconData,
                                    size: 14,
                                    color: isSelected
                                        ? Colors.white
                                        : const Color(0xFF475569),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    p['title'] as String,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                if (isSelected)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 4),
                                    child: Icon(
                                      LucideIcons.circleCheck,
                                      size: 16,
                                      color: Color(0xFF166534),
                                    ),
                                  )
                                else if (isCustom)
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _showCustomTemplate = false;
                                        _selectedPresetIndex = 0;
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF2F2),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: const Color(0xFFFECACA),
                                        ),
                                      ),
                                      child: const Text(
                                        '× Remove',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFDC2626),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              p['subtitle'] as String,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                height: 1.35,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ],
      ),
    );
  }

  // ── 3. Left Configuration Column ───────────────────────────────────────────

  Widget _buildLeftConfigurationColumn(BarcodeState barcodeState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDataInputCard(barcodeState),
        const SizedBox(height: 16),
        _buildLabelPrintInfoCard(barcodeState),
        const SizedBox(height: 16),
        _buildDimensionsStylingCard(),
      ],
    );
  }

  Widget _buildDataInputCard(BarcodeState barcodeState) {
    final codeLen = _codeValueController.text.length;
    final selectedProduct = barcodeState.selectedProduct;
    final formatError =
        _validateCodeForFormat(_codeValueController.text, _generationFormat);
    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardTitleRow(
            icon: LucideIcons.scanBarcode,
            title: 'Data Input & Format',
            iconBg: const Color(0xFFECFDF5),
            iconColor: const Color(0xFF15803D),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackFields = constraints.maxWidth < 460;
              final formatField = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Generation Format',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _generationFormat,
                    isExpanded: true,
                    decoration: _inputDecoration(),
                    items: _formatOptions
                        .map(
                          (f) => DropdownMenuItem(
                            value: f,
                            child: Text(
                              f,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _generationFormat = val);
                      }
                    },
                  ),
                ],
              );

              final codeField = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Code Value (SKU / ID)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$codeLen/40',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _codeValueController,
                    maxLength: 40,
                    decoration: _inputDecoration(
                      hintText: 'Enter Product Barcode / SKU / ID...',
                    ).copyWith(counterText: ''),
                  ),
                  if (selectedProduct != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (selectedProduct.hasAssignedBarcode)
                          ActionChip(
                            label: Text(
                              'Barcode: ${selectedProduct.barcode}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            onPressed: () => _codeValueController.text =
                                selectedProduct.barcode,
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(6),
                              border:
                                  Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: const Text(
                              'No assigned barcode (use Auto-Assign or enter temporary code)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        if (selectedProduct.sku.isNotEmpty)
                          ActionChip(
                            label: Text(
                              'Use SKU: ${selectedProduct.sku}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            onPressed: () =>
                                _codeValueController.text = selectedProduct.sku,
                          ),
                        ActionChip(
                          label: Text(
                            'Use ID: ${selectedProduct.id}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onPressed: () =>
                              _codeValueController.text = selectedProduct.id,
                        ),
                      ],
                    ),
                  ],
                  if (formatError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      formatError,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () =>
                        setState(() => _showCodeValueText = !_showCodeValueText),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD1FAE5)),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: Checkbox(
                              value: _showCodeValueText,
                              activeColor: const Color(0xFF15803D),
                              onChanged: (v) => setState(
                                () => _showCodeValueText = v ?? true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Show code value text on label',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _showCodeValueText
                                  ? const Color(0xFFDCFCE7)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _showCodeValueText ? 'Visible' : 'Hidden',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: _showCodeValueText
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );

              if (stackFields) {
                return Column(
                  children: [
                    formatField,
                    const SizedBox(height: 14),
                    codeField,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: formatField),
                  const SizedBox(width: 16),
                  Expanded(child: codeField),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () => setState(() => _encodePayload = !_encodePayload),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: Checkbox(
                      value: _encodePayload,
                      activeColor: const Color(0xFF15803D),
                      onChanged: (v) =>
                          setState(() => _encodePayload = v ?? false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(
                    LucideIcons.lock,
                    size: 13,
                    color: Color(0xFF15803D),
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Encode Title, Price & Custom Attributes directly inside QR/Barcode payload',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabelPrintInfoCard(BarcodeState barcodeState) {
    final titleLen = _productTitleController.text.length;
    final descLen = _descriptionController.text.length;
    final allProducts = barcodeState.products;
    final query = _filterByTitleInput
        ? _productTitleController.text.trim().toLowerCase()
        : '';
    final filteredProducts = allProducts.where((p) {
      if (query.isEmpty) return true;
      return p.name.toLowerCase().contains(query) ||
          p.sku.toLowerCase().contains(query) ||
          p.barcode.toLowerCase().contains(query) ||
          p.id.toLowerCase().contains(query);
    }).toList();

    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _cardTitleRow(
                  icon: LucideIcons.type,
                  title: 'Label Print Information & Pricing',
                  iconBg: const Color(0xFFECFDF5),
                  iconColor: const Color(0xFF15803D),
                ),
              ),
              if (barcodeState.isLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF15803D),
                  ),
                )
              else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Text(
                    '${allProducts.length} products loaded',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
            ],
          ),
          if (barcodeState.hasMoreThanLimit) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Text(
                barcodeState.totalCatalogCount != null
                    ? 'Showing ${allProducts.length} of ${barcodeState.totalCatalogCount} products (API limit: 500).'
                    : 'Loaded 500 products (API limit reached; additional catalog items may exist).',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF92400E),
                ),
              ),
            ),
          ],
          if (barcodeState.errorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      barcodeState.errorMessage!,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFFB91C1C),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(barcodeStateProvider.notifier).loadProducts(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),

          // Product Title / Name + inline searchable product dropdown
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'Product Title / Name',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$titleLen/50 chars',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _productTitleController,
            maxLength: 50,
            onChanged: (val) {
              setState(() {
                _filterByTitleInput = val.trim().isNotEmpty;
                _showProductDropdown = val.trim().isNotEmpty;
              });
            },
            decoration: _inputDecoration(
              hintText: 'Enter or select product title (max 50 chars)...',
              suffixIcon: IconButton(
                tooltip: 'Select inventory product',
                icon: Icon(
                  _showProductDropdown
                      ? LucideIcons.chevronUp
                      : LucideIcons.chevronDown,
                  size: 16,
                  color: const Color(0xFF64748B),
                ),
                onPressed: () {
                  setState(() {
                    _filterByTitleInput = false;
                    _showProductDropdown = !_showProductDropdown;
                  });
                },
              ),
            ).copyWith(counterText: ''),
          ),
          if (_showProductDropdown) ...[
            const SizedBox(height: 6),
            Container(
              constraints: const BoxConstraints(maxHeight: 240),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: filteredProducts.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No matching products found',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: filteredProducts.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        color: Color(0xFFF1F5F9),
                      ),
                      itemBuilder: (_, idx) {
                        final p = filteredProducts[idx];
                        final priceText = p.sellingPrice != null
                            ? (p.sellingPrice! % 1 == 0
                                ? '₹${p.sellingPrice!.toStringAsFixed(0)}'
                                : '₹${p.sellingPrice!.toStringAsFixed(2)}')
                            : '₹0';
                        final isSelected =
                            barcodeState.selectedProduct?.id == p.id;
                        return InkWell(
                          onTap: () => _loadProductIntoCanvas(p),
                          child: Container(
                            color: isSelected
                                ? const Color(0xFFF0FDF4)
                                : Colors.transparent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        p.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      priceText,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: p.hasAssignedBarcode
                                            ? const Color(0xFFDCFCE7)
                                            : const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.scanBarcode,
                                            size: 11,
                                            color: p.hasAssignedBarcode
                                                ? const Color(0xFF15803D)
                                                : const Color(0xFF92400E),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            p.hasAssignedBarcode
                                                ? p.barcode
                                                : 'No Barcode',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: p.hasAssignedBarcode
                                                  ? const Color(0xFF15803D)
                                                  : const Color(0xFF92400E),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      'SKU: ${p.sku.isEmpty ? 'N/A' : p.sku}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF64748B),
                                        fontWeight: FontWeight.w500,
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
          ],
          const SizedBox(height: 14),

          // Description / Variation
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'Description / Variation',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$descLen/60 chars',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _descriptionController,
            maxLength: 60,
            decoration: _inputDecoration(
              hintText: 'e.g., Size: L | Color: Navy (max 60 chars)',
            ).copyWith(counterText: ''),
          ),
          const SizedBox(height: 14),

          // Offer Price & Original MRP
          LayoutBuilder(
            builder: (context, constraints) {
              final stack = constraints.maxWidth < 400;
              final offerField = _labeledPriceField(
                label: 'OFFER PRICE (₹)',
                exampleHint: 'e.g., 999.00',
                controller: _priceController,
              );
              final mrpField = _labeledPriceField(
                label: 'ORIGINAL MRP (₹)',
                exampleHint: 'e.g., 1299.00',
                controller: _originalMrpController,
              );
              if (stack) {
                return Column(
                  children: [offerField, const SizedBox(height: 12), mrpField],
                );
              }
              return Row(
                children: [
                  Expanded(child: offerField),
                  const SizedBox(width: 14),
                  Expanded(child: mrpField),
                ],
              );
            },
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: Color(0xFFE2E8F0)),
          ),

          // Brand Store Logo & Quality Badge
          const Row(
            children: [
              Icon(LucideIcons.tag, size: 13, color: Color(0xFFD97706)),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'BRAND STORE LOGO & QUALITY BADGE',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final stack = constraints.maxWidth < 440;
              final logoPicker = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Store Logo',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: _pickLogoFile,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFF8FAFC),
                          side: const BorderSide(color: Color(0xFF94A3B8)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        child: const Text(
                          'Choose file',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _uploadedLogoName ?? 'No file chosen',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF15803D),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (_uploadedLogoBytes != null)
                        IconButton(
                          tooltip: 'Remove logo',
                          onPressed: () => setState(() {
                            _uploadedLogoName = null;
                            _uploadedLogoBytes = null;
                          }),
                          icon: const Icon(
                            LucideIcons.x,
                            size: 14,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Recommended image size: 200 × 200 px',
                    style: TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
                  ),
                ],
              );

              final badgeDropdown = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tag Badge Icon',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedBadge,
                    isExpanded: true,
                    decoration: _inputDecoration(),
                    items: _badgeOptions
                        .map(
                          (b) => DropdownMenuItem(
                            value: b,
                            child: Text(
                              b,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedBadge = v);
                    },
                  ),
                ],
              );

              if (stack) {
                return Column(
                  children: [
                    logoPicker,
                    const SizedBox(height: 12),
                    badgeDropdown,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: logoPicker),
                  const SizedBox(width: 16),
                  Expanded(child: badgeDropdown),
                ],
              );
            },
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: Color(0xFFE2E8F0)),
          ),

          // Custom Keys & Values
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CUSTOM KEYS & VALUES (${_customFields.length} / 25 ASSIGNED)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Assign multiple custom attributes to render on the barcode canvas.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _viewToggleBtn(
                    icon: LucideIcons.layoutGrid,
                    active: _isGridView,
                    onTap: () => setState(() => _isGridView = true),
                  ),
                  const SizedBox(width: 4),
                  _viewToggleBtn(
                    icon: LucideIcons.list,
                    active: !_isGridView,
                    onTap: () => setState(() => _isGridView = false),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: () => _addCustomField(),
                    icon: const Icon(LucideIcons.plus, size: 13),
                    label: const Text(
                      'Add Key-Value',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF14532D),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Quick Add chips
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Quick Add:',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
              ..._quickAddKeys.map((k) {
                return InkWell(
                  onTap: () => _addCustomField(k, ''),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Text(
                      '+ $k',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 12),

          if (_customFields.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                "No custom keys assigned yet. Click 'Add Key-Value' or quick-add presets above.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF64748B),
                ),
              ),
            )
          else
            Column(
              children: List.generate(_customFields.length, (i) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: TextField(
                          controller: _keyControllers[i],
                          decoration: _inputDecoration(hintText: 'Key (e.g. Exp Date)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 5,
                        child: TextField(
                          controller: _valueControllers[i],
                          decoration: _inputDecoration(hintText: 'Value (e.g. 12/2026)'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Remove field',
                        onPressed: () => _removeCustomField(i),
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 16,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }

  Widget _buildDimensionsStylingCard() {
    final ratio = _contrastRatio(_barColor, _bgTintColor);
    final isScannable = ratio >= 4.5;

    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardTitleRow(
            icon: LucideIcons.slidersHorizontal,
            title: 'Dimensions & Custom Canvas Styling',
            iconBg: const Color(0xFFECFDF5),
            iconColor: const Color(0xFF15803D),
          ),
          const SizedBox(height: 16),

          // Sliders row 1: Width Scale + Barcode Height
          LayoutBuilder(
            builder: (context, constraints) {
              final stack = constraints.maxWidth < 460;
              final widthSlider = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Width Scale',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_widthScale.toStringAsFixed(_widthScale % 1 == 0 ? 0 : 1)}x',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: _sliderTheme(context),
                    child: Slider(
                      value: _widthScale,
                      min: 1.0,
                      max: 4.0,
                      divisions: 6,
                      onChanged: (v) => setState(() => _widthScale = v),
                    ),
                  ),
                ],
              );

              final heightSlider = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Barcode Height (${_heightPx.round()}px)',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () =>
                            setState(() => _heightLocked = !_heightLocked),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _heightLocked
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _heightLocked
                                    ? LucideIcons.lock
                                    : LucideIcons.lockOpen,
                                size: 11,
                                color: _heightLocked
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFF64748B),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _heightLocked ? 'Height Locked' : 'Unlocked',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: _heightLocked
                                      ? const Color(0xFF15803D)
                                      : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: _sliderTheme(context),
                    child: Slider(
                      value: _heightPx,
                      min: 50.0,
                      max: 160.0,
                      divisions: 22,
                      onChanged: _heightLocked
                          ? null
                          : (v) => setState(() => _heightPx = v),
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _heightPresetChip('Compact', 60),
                      _heightPresetChip('Standard', 90),
                      _heightPresetChip('Tall', 120),
                      _heightPresetChip('Jumbo', 150),
                    ],
                  ),
                ],
              );

              if (stack) {
                return Column(
                  children: [
                    widthSlider,
                    const SizedBox(height: 12),
                    heightSlider,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: widthSlider),
                  const SizedBox(width: 18),
                  Expanded(child: heightSlider),
                ],
              );
            },
          ),

          const SizedBox(height: 14),

          // Sliders row 2: Font Size + Text Label toggle
          LayoutBuilder(
            builder: (context, constraints) {
              final stack = constraints.maxWidth < 460;
              final fontSlider = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Font Size',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_fontSize.round()}px',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: _sliderTheme(context),
                    child: Slider(
                      value: _fontSize,
                      min: 10.0,
                      max: 24.0,
                      divisions: 14,
                      onChanged: (v) => setState(() => _fontSize = v),
                    ),
                  ),
                ],
              );

              final textToggle = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Text Label',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () =>
                        setState(() => _showCodeValueText = !_showCodeValueText),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: Checkbox(
                            value: _showCodeValueText,
                            activeColor: const Color(0xFF15803D),
                            onChanged: (v) => setState(
                              () => _showCodeValueText = v ?? true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Flexible(
                          child: Text(
                            'Show code value text',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );

              if (stack) {
                return Column(
                  children: [
                    fontSlider,
                    const SizedBox(height: 10),
                    textToggle,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: fontSlider),
                  const SizedBox(width: 18),
                  Expanded(child: textToggle),
                ],
              );
            },
          ),

          const SizedBox(height: 14),

          // Color Pickers: Bar / QR Color + Background Tint
          LayoutBuilder(
            builder: (context, constraints) {
              final stack = constraints.maxWidth < 460;
              final barInput = _colorHexField(
                label: 'Bar / QR Color',
                color: _barColor,
                controller: _barHexController,
                onTapSwatch: () => _showColorPickerModal(false),
                onHexSubmitted: (val) {
                  final parsed = _parseHexColor(val);
                  if (parsed != null) setState(() => _barColor = parsed);
                },
              );
              final bgInput = _colorHexField(
                label: 'Background Tint',
                color: _bgTintColor,
                controller: _bgHexController,
                onTapSwatch: () => _showColorPickerModal(true),
                onHexSubmitted: (val) {
                  final parsed = _parseHexColor(val);
                  if (parsed != null) setState(() => _bgTintColor = parsed);
                },
              );
              if (stack) {
                return Column(
                  children: [barInput, const SizedBox(height: 12), bgInput],
                );
              }
              return Row(
                children: [
                  Expanded(child: barInput),
                  const SizedBox(width: 16),
                  Expanded(child: bgInput),
                ],
              );
            },
          ),

          const SizedBox(height: 14),

          // Quick Scannable Themes + Contrast Indicator
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Quick Scannable Themes:',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  _themeChip(
                    'Standard B&W',
                    Colors.black,
                    () => _applyTheme(Colors.black, '#000000', Colors.white, '#ffffff'),
                  ),
                  _themeChip(
                    'Thermal Slate',
                    const Color(0xFF0F172A),
                    () => _applyTheme(
                      const Color(0xFF0F172A),
                      '#0f172a',
                      const Color(0xFFF8FAFC),
                      '#f8fafc',
                    ),
                  ),
                  _themeChip(
                    'Forest Eco',
                    const Color(0xFF14532D),
                    () => _applyTheme(
                      const Color(0xFF14532D),
                      '#14532d',
                      const Color(0xFFF0FDF4),
                      '#f0fdf4',
                    ),
                  ),
                  _themeChip(
                    'Corporate Navy',
                    const Color(0xFF1E3A8A),
                    () => _applyTheme(
                      const Color(0xFF1E3A8A),
                      '#1e3a8a',
                      const Color(0xFFEFF6FF),
                      '#eff6ff',
                    ),
                  ),
                ],
              ),
              Text(
                'Contrast: ${ratio.toStringAsFixed(0)}:1 (${isScannable ? '✓ Scannable' : '⚠ Low Contrast'})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isScannable
                      ? const Color(0xFF15803D)
                      : const Color(0xFFD97706),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Barcode Placement Inside Label
          const Row(
            children: [
              Icon(LucideIcons.mapPin, size: 13, color: Color(0xFFDC2626)),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Barcode Placement Inside Label',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 420 ? 4 : 2;
              const spacing = 8.0;
              final w = (constraints.maxWidth - spacing * (cols - 1)) / cols;
              final options = [
                {'label': 'Top', 'icon': LucideIcons.arrowUp},
                {'label': 'Center', 'icon': LucideIcons.alignCenter},
                {'label': 'Bottom', 'icon': LucideIcons.arrowDown},
                {'label': 'Split (Side)', 'icon': LucideIcons.columns2},
              ];
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: options.map((opt) {
                  final label = opt['label'] as String;
                  final active = _barcodePlacement == label;
                  return SizedBox(
                    width: w,
                    child: InkWell(
                      onTap: () => setState(() => _barcodePlacement = label),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 6,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xFFF0FDF4)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: active
                                ? const Color(0xFF166534)
                                : const Color(0xFFE2E8F0),
                            width: active ? 1.4 : 1.0,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              opt['icon'] as IconData,
                              size: 14,
                              color: active
                                  ? const Color(0xFF166534)
                                  : const Color(0xFF64748B),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: active
                                    ? const Color(0xFF166534)
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),

          const SizedBox(height: 16),

          // Barcode Graphic Alignment
          const Row(
            children: [
              Icon(LucideIcons.alignCenter, size: 13, color: Color(0xFF475569)),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Barcode Graphic Alignment',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: ['Left', 'Center', 'Right'].map((align) {
              final active = _graphicAlignment == align;
              final icon = align == 'Left'
                  ? LucideIcons.alignLeft
                  : (align == 'Right'
                      ? LucideIcons.alignRight
                      : LucideIcons.alignCenter);
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: align == 'Right' ? 0 : 8),
                  child: InkWell(
                    onTap: () => setState(() => _graphicAlignment = align),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: active ? const Color(0xFFF0FDF4) : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active
                              ? const Color(0xFF166534)
                              : const Color(0xFFE2E8F0),
                          width: active ? 1.4 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            icon,
                            size: 13,
                            color: active
                                ? const Color(0xFF166534)
                                : const Color(0xFF64748B),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              align,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: active
                                    ? const Color(0xFF166534)
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

          // Print View Page Placement
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      LucideIcons.printer,
                      size: 13,
                      color: Color(0xFF475569),
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Print View Page Placement',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 420 ? 3 : 1;
                    const spacing = 8.0;
                    final w = (constraints.maxWidth - spacing * (cols - 1)) / cols;
                    final options = [
                      {
                        'title': 'Thermal Roll (0-Margin)',
                        'sub': 'TSC/Zebra/Rollo edge-to-edge',
                      },
                      {
                        'title': 'Single Centered',
                        'sub': 'Standard single label',
                      },
                      {
                        'title': 'A4 Sheet Grid',
                        'sub': 'Multi-label sticker sheet',
                      },
                    ];

                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: options.map((opt) {
                        final title = opt['title']!;
                        final active = _printPlacement == title;
                        return SizedBox(
                          width: w,
                          child: InkWell(
                            onTap: () =>
                                setState(() => _printPlacement = title),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: active
                                    ? const Color(0xFFF0FDF4)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active
                                      ? const Color(0xFF166534)
                                      : const Color(0xFFE2E8F0),
                                  width: active ? 1.4 : 1.0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: active
                                          ? const Color(0xFF166534)
                                          : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    opt['sub']!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 4. Right Live Canvas Column ────────────────────────────────────────────

  Widget _buildRightLiveCanvasColumn(List<Map<String, dynamic>> presets) {
    final activePreset = presets[_selectedPresetIndex];
    final presetId = activePreset['id'] as String;
    final presetTitle = activePreset['title'] as String;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header bar
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const Text(
                      'LIVE CANVAS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          presetTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _dot(const Color(0xFFEF4444)),
                        const SizedBox(width: 5),
                        _dot(const Color(0xFFF59E0B)),
                        const SizedBox(width: 5),
                        _dot(const Color(0xFF10B981)),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),

              // Checkerboard Preview Surface
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                child: CustomPaint(
                  painter: const CheckerboardPainter(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 24,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RepaintBoundary(
                          key: _canvasBoundaryKey,
                          child: BarcodeLabelCanvasCard(
                            presetId: presetId,
                            generationFormat: _generationFormat,
                            codeValue: _codeValueController.text,
                            encodedPayload: _buildEncodedPayload(),
                            showCodeValueText: _showCodeValueText,
                            productTitle: _productTitleController.text,
                            description: _descriptionController.text,
                            offerPrice: _priceController.text,
                            originalMrp: _originalMrpController.text,
                            discountLabel: _calculateDiscount(),
                            logoBytes: _uploadedLogoBytes,
                            selectedBadge: _selectedBadge,
                            customFields: _customFields,
                            isGridView: _isGridView,
                            widthScale: _widthScale,
                            heightPx: _heightPx,
                            fontSize: _fontSize,
                            barColor: _barColor,
                            bgTintColor: _bgTintColor,
                            barcodePlacement: _barcodePlacement,
                            graphicAlignment: _graphicAlignment,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            'Format: ${_formatShortCode()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Pro Labeling Tip Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFBFDBFE)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.slidersHorizontal,
                size: 15,
                color: Color(0xFF2563EB),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pro Labeling Tip',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Select stock products above or upload CSV spreadsheets to generate labels in bulk with strikethrough MRP & store badges.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Shared Styling Helpers ─────────────────────────────────────────────────

  Widget _sectionCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _cardTitleRow({
    required IconData icon,
    required String title,
    required Color iconBg,
    required Color iconColor,
  }) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({
    String? hintText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: Color(0xFF166534), width: 1.4),
      ),
    );
  }

  Widget _labeledPriceField({
    required String label,
    required String exampleHint,
    required TextEditingController controller,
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
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF15803D),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              exampleHint,
              style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _inputDecoration(hintText: exampleHint),
        ),
      ],
    );
  }

  Widget _viewToggleBtn({
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: active ? const Color(0xFFECFDF5) : Colors.white,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: active ? const Color(0xFF166534) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Icon(
          icon,
          size: 14,
          color: active ? const Color(0xFF166534) : const Color(0xFF64748B),
        ),
      ),
    );
  }

  SliderThemeData _sliderTheme(BuildContext context) {
    return SliderTheme.of(context).copyWith(
      activeTrackColor: const Color(0xFF15803D),
      inactiveTrackColor: const Color(0xFFE2E8F0),
      thumbColor: const Color(0xFF15803D),
      overlayColor: const Color(0xFF15803D).withValues(alpha: 0.12),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
    );
  }

  Widget _heightPresetChip(String label, double height) {
    final active = (_heightPx - height).abs() < 1.0;
    return InkWell(
      onTap: () => setState(() {
        _heightLocked = false;
        _heightPx = height;
      }),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: active ? const Color(0xFF166534) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: active ? const Color(0xFF166534) : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _colorHexField({
    required String label,
    required Color color,
    required TextEditingController controller,
    required VoidCallback onTapSwatch,
    required ValueChanged<String> onHexSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          onChanged: onHexSubmitted,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          decoration: _inputDecoration().copyWith(
            prefixIcon: GestureDetector(
              onTap: onTapSwatch,
              child: Container(
                margin: const EdgeInsets.all(8),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _themeChip(String label, Color dotColor, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color c) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );
  }
}

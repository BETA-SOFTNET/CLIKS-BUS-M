import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../widgets/app_ui_kit.dart';
import '../providers/products_state_provider.dart';

class ProductBulkImportDialog extends ConsumerStatefulWidget {
  const ProductBulkImportDialog({super.key});

  @override
  ConsumerState<ProductBulkImportDialog> createState() =>
      _ProductBulkImportDialogState();
}

class _ProductBulkImportDialogState
    extends ConsumerState<ProductBulkImportDialog> {
  final TextEditingController _csvCtrl = TextEditingController();
  bool _isImporting = false;
  String? _errorMessage;
  String? _selectedFileName;

  @override
  void dispose() {
    _csvCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCsvFile() async {
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'txt'],
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      if (file.bytes != null) {
        _csvCtrl.text = utf8.decode(
          file.bytes!,
          allowMalformed: true,
        );
        if (mounted) {
          setState(() {
            _selectedFileName = file.name;
            _errorMessage = null;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Unable to read CSV file: $e';
        });
      }
    }
  }

  List<Map<String, dynamic>> _parseCsvLines(String raw) {
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return const [];

    var startIdx = 0;
    if (lines.first.toLowerCase().contains('name') &&
        lines.first.toLowerCase().contains('sku')) {
      startIdx = 1;
    }

    final out = <Map<String, dynamic>>[];
    for (var i = startIdx; i < lines.length; i++) {
      final cols = lines[i].split(',').map((c) => c.trim()).toList();
      if (cols.isEmpty || cols[0].isEmpty) continue;
      out.add({
        'name': cols[0],
        if (cols.length > 1 && cols[1].isNotEmpty) 'sku': cols[1],
        if (cols.length > 2)
          'selling_price': double.tryParse(cols[2]) ?? 0.0,
        if (cols.length > 3)
          'purchase_price': double.tryParse(cols[3]) ?? 0.0,
        if (cols.length > 4)
          'stock_quantity': int.tryParse(cols[4]) ?? 0,
        if (cols.length > 5) 'gst_rate': int.tryParse(cols[5]) ?? 18,
        if (cols.length > 6 && cols[6].isNotEmpty) 'hsn_code': cols[6],
      });
    }
    return out;
  }

  Future<void> _submit() async {
    final items = _parseCsvLines(_csvCtrl.text);
    if (items.isEmpty) {
      setState(
        () => _errorMessage =
            'Paste at least one CSV row: Name,SKU,SellingPrice,PurchasePrice,Stock,GST,HSN',
      );
      return;
    }

    setState(() {
      _isImporting = true;
      _errorMessage = null;
    });

    try {
      final result = await ref
          .read(productsStateProvider.notifier)
          .importProductsJson(items);
      if (mounted) {
        Navigator.of(context).pop();
        AppSnackbar.show(
          context,
          'Bulk import complete: ${result.imported} imported, ${result.failed} failed.',
          type: result.failed > 0 ? SnackType.warning : SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isImporting = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCE7F3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.uploadCloud,
                      size: 20,
                      color: Color(0xFFE11D48),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bulk Import (CSV)',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Format: Name, SKU, Sell Price, Buy Price, Stock, GST, HSN',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: _isImporting ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isImporting ? null : _pickCsvFile,
                    icon: const Icon(LucideIcons.upload, size: 15),
                    label: const Text(
                      'Upload CSV File',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0F172A),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  if (_selectedFileName != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Text(
                        _selectedFileName!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF065F46),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _csvCtrl,
                enabled: !_isImporting,
                maxLines: 6,
                decoration: InputDecoration(
                  hintText:
                      'Water Can 20L,WC-20L,100,40,120,18,2201\nRice Bag 25kg,RB-25,1400,1150,40,5,1006',
                  hintStyle: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF94A3B8),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isImporting ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: _isImporting ? null : _submit,
                    icon: _isImporting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(LucideIcons.upload, size: 15),
                    label: const Text('Import Products'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE11D48),
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

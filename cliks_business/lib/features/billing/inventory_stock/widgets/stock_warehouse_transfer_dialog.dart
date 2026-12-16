import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../widgets/app_ui_kit.dart';
import '../models/stock_models.dart';
import '../providers/stocks_state_provider.dart';

class StockWarehouseTransferDialog extends ConsumerStatefulWidget {
  const StockWarehouseTransferDialog({super.key});

  @override
  ConsumerState<StockWarehouseTransferDialog> createState() =>
      _StockWarehouseTransferDialogState();
}

class _StockWarehouseTransferDialogState
    extends ConsumerState<StockWarehouseTransferDialog> {
  String? _selectedProductId;
  String? _fromWarehouseId;
  String? _toWarehouseId;
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  final TextEditingController _notesCtrl = TextEditingController();
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(int availableSourceQty) async {
    if (_selectedProductId == null || _selectedProductId!.isEmpty) {
      setState(() => _errorMessage = 'Please select a product.');
      return;
    }
    if (_fromWarehouseId == null || _toWarehouseId == null) {
      setState(() => _errorMessage = 'Select both source and destination warehouses.');
      return;
    }
    if (_fromWarehouseId == _toWarehouseId) {
      setState(() => _errorMessage = 'Source and destination warehouses must differ.');
      return;
    }
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (qty <= 0) {
      setState(() => _errorMessage = 'Transfer quantity must be greater than 0.');
      return;
    }
    if (qty > availableSourceQty) {
      setState(
        () => _errorMessage =
            'Insufficient source stock ($availableSourceQty available).',
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ref.read(stocksStateProvider.notifier).transferStock(
            productId: _selectedProductId!,
            fromWarehouseId: _fromWarehouseId!,
            toWarehouseId: _toWarehouseId!,
            quantity: qty,
            notes: _notesCtrl.text.trim(),
          );
      if (mounted) {
        Navigator.of(context).pop();
        AppSnackbar.show(
          context,
          'Transferred $qty unit(s) between warehouses.',
          type: SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(stocksStateProvider);
    final stocks = state.stocks;

    // Build product dropdown options with prices from productsById (fallback to stocks)
    final productMap = <String, String>{};
    for (final p in state.productsById.values) {
      if (p.id.isEmpty) continue;
      final price = p.purchasePrice > 0 ? p.purchasePrice : p.sellingPrice;
      final skuTag = p.sku.trim().isNotEmpty ? ' (${p.sku.trim()})' : '';
      productMap[p.id] = '${p.name}$skuTag • ${formatInr(price)}';
    }
    for (final s in stocks) {
      final meta = state.productMetaFor(s);
      final pid = s.productId.isNotEmpty ? s.productId : (meta?.id ?? s.id);
      if (pid.isEmpty || productMap.containsKey(pid)) continue;
      final price = s.effectiveUnitCost(meta?.purchasePrice) ?? 0.0;
      final skuTag = s.sku.trim().isNotEmpty ? ' (${s.sku.trim()})' : '';
      productMap[pid] = '${s.productName}$skuTag • ${formatInr(price)}';
    }

    // Warehouses from /warehouses or derived from stocks
    final warehouseList = state.warehouses.isNotEmpty
        ? state.warehouses
        : stocks
            .map(
              (s) => StockWarehouseOption(
                id: s.warehouseId.isNotEmpty ? s.warehouseId : state.warehouseNameFor(s),
                name: state.warehouseNameFor(s),
              ),
            )
            .fold<Map<String, StockWarehouseOption>>({}, (map, w) {
              if (w.id.isNotEmpty) map[w.id] = w;
              return map;
            })
            .values
            .toList();

    if (_selectedProductId == null && productMap.isNotEmpty) {
      _selectedProductId = productMap.keys.first;
    }
    if (_fromWarehouseId == null && warehouseList.isNotEmpty) {
      _fromWarehouseId = warehouseList.first.id;
    }
    if (_toWarehouseId == null && warehouseList.length > 1) {
      _toWarehouseId = warehouseList[1].id;
    }

    final fromWhName = warehouseList
        .where((w) => w.id == _fromWarehouseId)
        .map((w) => w.name.trim().toLowerCase())
        .firstOrNull;
    final selectedMeta =
        _selectedProductId != null ? state.productsById[_selectedProductId!] : null;

    final sourceStockMatch = stocks.where((s) {
      final meta = state.productMetaFor(s);
      final sameProd = s.productId == _selectedProductId ||
          meta?.id == _selectedProductId ||
          (selectedMeta != null &&
              s.productName.trim().toLowerCase() ==
                  selectedMeta.name.trim().toLowerCase() &&
              (selectedMeta.sku.isEmpty ||
                  s.sku.trim().toLowerCase() ==
                      selectedMeta.sku.trim().toLowerCase()));
      if (!sameProd) return false;
      final whName = state.warehouseNameFor(s).trim().toLowerCase();
      return s.warehouseId == _fromWarehouseId ||
          (fromWhName != null && whName == fromWhName);
    });
    var availableSourceQty = sourceStockMatch.fold<int>(
      0,
      (sum, s) => sum + s.effectiveAvailableStock,
    );
    if (availableSourceQty == 0 && selectedMeta != null) {
      final metaWh = selectedMeta.warehouseName.trim().toLowerCase();
      if (selectedMeta.warehouseId == _fromWarehouseId ||
          (fromWhName != null && metaWh == fromWhName)) {
        availableSourceQty =
            (selectedMeta.quantity - selectedMeta.damagedStock - selectedMeta.expiredStock)
                .clamp(0, selectedMeta.quantity);
      }
    }

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Warehouse Stock Transfer',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Product *',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: productMap.containsKey(_selectedProductId)
                    ? _selectedProductId
                    : null,
                isExpanded: true,
                decoration: _deco('Select product'),
                items: productMap.entries
                    .map(
                      (e) => DropdownMenuItem(
                        value: e.key,
                        child: Text(e.value, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: _isSaving
                    ? null
                    : (v) => setState(() => _selectedProductId = v),
              ),
              const SizedBox(height: 12),
              const Text(
                'From Warehouse *',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: warehouseList.any((w) => w.id == _fromWarehouseId)
                    ? _fromWarehouseId
                    : null,
                isExpanded: true,
                decoration: _deco('Source warehouse'),
                items: warehouseList
                    .map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(w.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: _isSaving
                    ? null
                    : (v) => setState(() => _fromWarehouseId = v),
              ),
              const SizedBox(height: 6),
              Text(
                'Available Source Stock: $availableSourceQty',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF15803D),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'To Warehouse *',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: warehouseList.any((w) => w.id == _toWarehouseId)
                    ? _toWarehouseId
                    : null,
                isExpanded: true,
                decoration: _deco('Destination warehouse'),
                items: warehouseList
                    .map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(w.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: _isSaving
                    ? null
                    : (v) => setState(() => _toWarehouseId = v),
              ),
              const SizedBox(height: 12),
              const Text(
                'Transfer Quantity *',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _qtyCtrl,
                enabled: !_isSaving,
                keyboardType: TextInputType.number,
                decoration: _deco('Enter quantity'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Notes',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _notesCtrl,
                enabled: !_isSaving,
                decoration: _deco('Optional transfer notes'),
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
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed:
                        _isSaving ? null : () => _submit(availableSourceQty),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Submit Transfer'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _deco(String hint) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    );
  }
}

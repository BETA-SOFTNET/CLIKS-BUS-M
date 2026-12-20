import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../widgets/app_ui_kit.dart';
import '../models/stock_models.dart';
import '../providers/stocks_state_provider.dart';

class AdjustStockCountsDialog extends ConsumerStatefulWidget {
  final StockRecordModel? initialStock;

  const AdjustStockCountsDialog({super.key, this.initialStock});

  @override
  ConsumerState<AdjustStockCountsDialog> createState() =>
      _AdjustStockCountsDialogState();
}

class _AdjustStockCountsDialogState
    extends ConsumerState<AdjustStockCountsDialog> {
  String? _selectedStockId;
  String _adjustmentType = 'increase';
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  final TextEditingController _reasonCtrl = TextEditingController();
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedStockId = widget.initialStock?.id;
    _qtyCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(StockRecordModel? selected) async {
    if (selected == null) {
      setState(() => _errorMessage = 'Please select a stock record.');
      return;
    }
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (qty <= 0) {
      setState(() => _errorMessage = 'Adjustment quantity must be greater than 0.');
      return;
    }
    if (_adjustmentType == 'decrease' && qty > selected.quantity) {
      setState(
        () => _errorMessage =
            'Cannot decrease by $qty; current stock is ${selected.quantity}.',
      );
      return;
    }
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(() => _errorMessage = 'Please enter an adjustment reason.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final state = ref.read(stocksStateProvider);
      final meta = state.productMetaFor(selected);
      final resolvedProductId = selected.productId.isNotEmpty
          ? selected.productId
          : (meta?.id ?? selected.id);
      final resolvedWarehouse = selected.warehouseId.isNotEmpty
          ? selected.warehouseId
          : state.warehouseNameFor(selected);
      await ref.read(stocksStateProvider.notifier).adjustStock(
            stockId: selected.id,
            productId: resolvedProductId,
            warehouseId: resolvedWarehouse,
            adjustmentType: _adjustmentType,
            quantity: qty,
            reason: reason,
          );
      if (mounted) {
        Navigator.of(context).pop();
        AppSnackbar.show(
          context,
          'Stock adjusted for ${selected.productName} (${selected.warehouseName}).',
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

    StockRecordModel? selected;
    if (stocks.isNotEmpty) {
      final match = stocks.where((s) => s.id == _selectedStockId).toList();
      selected = match.isNotEmpty ? match.first : stocks.first;
      _selectedStockId ??= selected.id;
    }

    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final previewQty = selected == null
        ? 0
        : (_adjustmentType == 'increase'
            ? selected.quantity + qty
            : (selected.quantity - qty).clamp(0, 1 << 30));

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
                      'Adjust Stock Counts',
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
                'Product & Warehouse *',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: selected?.id,
                isExpanded: true,
                decoration: _deco('Select stock item'),
                items: stocks
                    .map(
                      (s) => DropdownMenuItem(
                        value: s.id,
                        child: Text(
                          '${s.productName} (${s.warehouseName}) — ${s.quantity} ${s.unit}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _isSaving
                    ? null
                    : (v) => setState(() => _selectedStockId = v),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _previewTile(
                      'Current Stock',
                      selected != null ? '${selected.quantity}' : '—',
                      const Color(0xFFF8FAFC),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _previewTile(
                      'New Stock Preview',
                      selected != null ? '$previewQty' : '—',
                      const Color(0xFFECFDF5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Adjustment Type',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Increase (+)'),
                    selected: _adjustmentType == 'increase',
                    onSelected: (_) =>
                        setState(() => _adjustmentType = 'increase'),
                  ),
                  ChoiceChip(
                    label: const Text('Decrease (-)'),
                    selected: _adjustmentType == 'decrease',
                    onSelected: (_) =>
                        setState(() => _adjustmentType = 'decrease'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Adjustment Quantity *',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _qtyCtrl,
                enabled: !_isSaving,
                keyboardType: TextInputType.number,
                decoration: _deco('Enter quantity'),
              ),
              const SizedBox(height: 14),
              const Text(
                'Reason *',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _reasonCtrl,
                enabled: !_isSaving,
                decoration: _deco('e.g. New stock received / Cycle count'),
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
                    onPressed: _isSaving ? null : () => _submit(selected),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF166534),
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
                        : const Text('Submit Adjustment'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _previewTile(String label, String value, Color bg) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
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

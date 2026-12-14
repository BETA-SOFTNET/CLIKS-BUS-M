import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/warehouse_models.dart';
import '../providers/warehouses_state_provider.dart';

class GoodsInwardReceiptDialog extends ConsumerStatefulWidget {
  const GoodsInwardReceiptDialog({super.key});

  @override
  ConsumerState<GoodsInwardReceiptDialog> createState() =>
      _GoodsInwardReceiptDialogState();
}

class _GoodsInwardReceiptDialogState
    extends ConsumerState<GoodsInwardReceiptDialog> {
  final _formKey = GlobalKey<FormState>();
  String? _selectedPurchaseId;
  final _manualRefCtrl = TextEditingController();
  String? _selectedProductId;
  final _qtyCtrl = TextEditingController();
  late final TextEditingController _staffCtrl;
  String? _selectedWarehouseId;
  final _notesCtrl = TextEditingController();

  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final state = ref.read(warehousesStateProvider);
    _staffCtrl = TextEditingController(text: state.currentStaffName);

    final activeWh = state.warehouses.where((w) => w.isActive).toList();
    if (activeWh.isNotEmpty) {
      _selectedWarehouseId = activeWh.first.id;
    } else if (state.warehouses.isNotEmpty) {
      _selectedWarehouseId = state.warehouses.first.id;
    }

    final openPos = state.purchasesLookup
        .where((p) => p.items.any((it) => it.remainingQty > 0))
        .toList();
    if (openPos.isNotEmpty) {
      _selectedPurchaseId = openPos.first.id;
      final firstItem =
          openPos.first.items.firstWhere((it) => it.remainingQty > 0);
      _selectedProductId = firstItem.productId;
    } else if (state.productsById.isNotEmpty) {
      _selectedProductId = state.productsById.keys.first;
    }
  }

  @override
  void dispose() {
    _manualRefCtrl.dispose();
    _qtyCtrl.dispose();
    _staffCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(WarehousesState state) async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;

    final productId = _selectedProductId ?? '';
    final warehouseId = _selectedWarehouseId ?? '';
    if (productId.isEmpty) {
      setState(() => _error = 'Please select a valid product.');
      return;
    }
    if (warehouseId.isEmpty) {
      setState(() => _error = 'Please select a destination warehouse.');
      return;
    }

    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (qty <= 0) {
      setState(() => _error = 'Received quantity must be greater than 0.');
      return;
    }

    PurchaseOrderLookupModel? selectedPo;
    if (_selectedPurchaseId != null && _selectedPurchaseId!.isNotEmpty) {
      for (final p in state.purchasesLookup) {
        if (p.id == _selectedPurchaseId) {
          selectedPo = p;
          break;
        }
      }
    }

    if (selectedPo != null && selectedPo.items.isNotEmpty) {
      final matches =
          selectedPo.items.where((it) => it.productId == productId).toList();
      if (matches.isEmpty) {
        setState(
          () => _error =
              'Selected product does not belong to purchase ${selectedPo!.purchaseNumber}.',
        );
        return;
      }
      final line = matches.first;
      if (line.orderedQty > 0 && qty > line.remainingQty) {
        setState(
          () => _error =
              'Received qty ($qty) exceeds remaining PO quantity (${line.remainingQty}).',
        );
        return;
      }
    }

    final billRef = selectedPo != null
        ? selectedPo.purchaseNumber
        : _manualRefCtrl.text.trim();
    if (billRef.isEmpty) {
      setState(() => _error = 'Please enter or select a Purchase Bill / Ref ID.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref.read(warehousesStateProvider.notifier).logGoodsInwardReceipt(
            purchaseId: selectedPo?.id,
            purchaseBillRef: billRef,
            productId: productId,
            warehouseId: warehouseId,
            quantity: qty,
            receivedBy: _staffCtrl.text.trim(),
            notes: _notesCtrl.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Goods inward receipt recorded successfully.'),
          backgroundColor: Color(0xFF7C3AED),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(warehousesStateProvider);
    final warehouses = state.warehouses;
    final purchases = state.purchasesLookup;

    PurchaseOrderLookupModel? activePo;
    if (_selectedPurchaseId != null && _selectedPurchaseId!.isNotEmpty) {
      for (final p in purchases) {
        if (p.id == _selectedPurchaseId) {
          activePo = p;
          break;
        }
      }
    }

    final productOptions = <DropdownMenuItem<String>>[];
    if (activePo != null && activePo.items.isNotEmpty) {
      for (final line in activePo.items) {
        productOptions.add(
          DropdownMenuItem(
            value: line.productId,
            child: Text(
              '${line.productName} (Ord: ${line.orderedQty}, Rem: ${line.remainingQty} ${line.unit})',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
            ),
          ),
        );
      }
    } else {
      for (final p in state.productsById.values) {
        productOptions.add(
          DropdownMenuItem(
            value: p.id,
            child: Text(
              p.sku.isNotEmpty ? '${p.name} (${p.sku})' : p.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
            ),
          ),
        );
      }
    }

    final effectiveProductValue = productOptions.any(
      (i) => i.value == _selectedProductId,
    )
        ? _selectedProductId
        : (productOptions.isNotEmpty ? productOptions.first.value : null);

    final effectiveWarehouseValue = warehouses.any(
      (w) => w.id == _selectedWarehouseId,
    )
        ? _selectedWarehouseId
        : (warehouses.isNotEmpty ? warehouses.first.id : null);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 490,
          constraints: const BoxConstraints(maxWidth: 510, maxHeight: 720),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Goods Inward Receipt',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _submitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            LucideIcons.x,
                            size: 16,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    Container(
                      width: double.infinity,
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
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _label('Purchase Bill / Ref ID *'),
                  DropdownButtonFormField<String>(
                    initialValue: purchases.any(
                      (p) => p.id == _selectedPurchaseId,
                    )
                        ? _selectedPurchaseId
                        : '',
                    isExpanded: true,
                    decoration: _dec(''),
                    items: [
                      const DropdownMenuItem<String>(
                        value: '',
                        child: Text(
                          'Manual / Direct Receipt Reference',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      ...purchases.map(
                        (p) => DropdownMenuItem<String>(
                          value: p.id,
                          child: Text(
                            '${p.purchaseNumber}${p.supplierName.isNotEmpty ? ' • ${p.supplierName}' : ''}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _selectedPurchaseId =
                            (val == null || val.isEmpty) ? null : val;
                        if (_selectedPurchaseId != null) {
                          final po = purchases.firstWhere(
                            (p) => p.id == _selectedPurchaseId,
                          );
                          if (po.items.isNotEmpty) {
                            _selectedProductId = po.items.first.productId;
                          }
                        } else if (state.productsById.isNotEmpty) {
                          _selectedProductId = state.productsById.keys.first;
                        }
                      });
                    },
                  ),
                  if (activePo == null) ...[
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _manualRefCtrl,
                      decoration: _dec('e.g. PO-2026-001 or Bill Ref'),
                      validator: (v) =>
                          (activePo == null && (v == null || v.trim().isEmpty))
                              ? 'Purchase bill reference is required'
                              : null,
                    ),
                  ],
                  const SizedBox(height: 14),
                  _label('Product Name *'),
                  DropdownButtonFormField<String>(
                    initialValue: effectiveProductValue,
                    isExpanded: true,
                    decoration: _dec('Select product'),
                    items: productOptions,
                    onChanged: (val) =>
                        setState(() => _selectedProductId = val),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Product selection is required'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  _label('Received Quantity *'),
                  TextFormField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: _dec('e.g. 25'),
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim()) ?? 0;
                      return n <= 0 ? 'Enter quantity > 0' : null;
                    },
                  ),
                  const SizedBox(height: 14),
                  _label('Received By / Staff *'),
                  TextFormField(
                    controller: _staffCtrl,
                    decoration: _dec('Receiving staff name'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Receiving staff is required'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  _label('Receiving Destination Warehouse *'),
                  DropdownButtonFormField<String>(
                    initialValue: effectiveWarehouseValue,
                    isExpanded: true,
                    decoration: _dec('Select warehouse'),
                    items: warehouses
                        .map(
                          (w) => DropdownMenuItem(
                            value: w.id,
                            child: Text(
                              w.code.isNotEmpty
                                  ? '${w.name} (${w.code})'
                                  : w.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) =>
                        setState(() => _selectedWarehouseId = val),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Destination warehouse is required'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  _label('Inspection Notes (Optional)'),
                  TextFormField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: _dec('Remarks or quality verification note'),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: _submitting ? null : () => _submit(state),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Log Good Inward Receipt',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
      );

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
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

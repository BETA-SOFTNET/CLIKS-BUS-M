import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../widgets/app_ui_kit.dart';
import '../models/product_models.dart';
import '../providers/products_state_provider.dart';

enum StockAdjustmentMode { stockIn, stockOut }

class ProductStockAdjustmentDialog extends ConsumerStatefulWidget {
  final ProductModel product;
  final StockAdjustmentMode mode;

  const ProductStockAdjustmentDialog({
    super.key,
    required this.product,
    required this.mode,
  });

  @override
  ConsumerState<ProductStockAdjustmentDialog> createState() =>
      _ProductStockAdjustmentDialogState();
}

class _ProductStockAdjustmentDialogState
    extends ConsumerState<ProductStockAdjustmentDialog> {
  final TextEditingController _volumeCtrl = TextEditingController(text: '1');
  bool _isSaving = false;
  String? _errorMessage;

  bool get _isStockIn => widget.mode == StockAdjustmentMode.stockIn;

  @override
  void dispose() {
    _volumeCtrl.dispose();
    super.dispose();
  }

  Future<void> _commit() async {
    final volume = int.tryParse(_volumeCtrl.text.trim()) ?? 0;
    if (volume <= 0) {
      setState(() => _errorMessage = 'Adjustment volume must be greater than 0.');
      return;
    }
    if (widget.product.isUnlimited) {
      setState(() => _errorMessage = 'Unlimited products do not track physical stock.');
      return;
    }
    if (!_isStockIn && volume > widget.product.stockQuantity) {
      setState(
        () => _errorMessage =
            'Cannot deplete $volume units; only ${widget.product.stockQuantity} in stock.',
      );
      return;
    }

    final nextQty = _isStockIn
        ? widget.product.stockQuantity + volume
        : widget.product.stockQuantity - volume;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ref.read(productsStateProvider.notifier).adjustStockQuantity(
            widget.product,
            newStockQuantity: nextQty,
          );
      if (mounted) {
        Navigator.of(context).pop();
        AppSnackbar.show(
          context,
          '${_isStockIn ? 'Inducted' : 'Depleted'} $volume unit(s) for ${widget.product.name}. New stock: $nextQty.',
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
    final title =
        _isStockIn ? 'Induct Stock (Stock In)' : 'Deplete Stock (Stock Out)';
    final btnText =
        _isStockIn ? 'Commit Stock Induction' : 'Commit Stock Depletion';
    final btnColor =
        _isStockIn ? const Color(0xFF166534) : const Color(0xFFDC2626);

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Product: ${widget.product.name}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Current Catalog Stock',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      widget.product.isUnlimited
                          ? '∞ Unlimited'
                          : '${widget.product.stockQuantity} ${widget.product.unit}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Adjustment Volume',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _volumeCtrl,
                enabled: !_isSaving,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Enter quantity',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF991B1B),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _isSaving ? null : _commit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: btnColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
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
                        : Text(
                            btnText,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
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

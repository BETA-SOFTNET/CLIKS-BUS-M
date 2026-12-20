import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/stock_models.dart';
import '../providers/stocks_state_provider.dart';

class StockMovementHistoryDialog extends ConsumerStatefulWidget {
  final StockRecordModel stock;

  const StockMovementHistoryDialog({super.key, required this.stock});

  @override
  ConsumerState<StockMovementHistoryDialog> createState() =>
      _StockMovementHistoryDialogState();
}

class _StockMovementHistoryDialogState
    extends ConsumerState<StockMovementHistoryDialog> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(stocksStateProvider.notifier).loadHistory(
            productId: widget.stock.productId,
            warehouseId: widget.stock.warehouseId,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(stocksStateProvider);
    final list = state.movements
        .where(
          (m) =>
              m.productId == widget.stock.productId &&
              (m.warehouseId.isEmpty ||
                  m.warehouseId == widget.stock.warehouseId),
        )
        .toList();

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 540),
        child: Padding(
          padding: const EdgeInsets.all(22),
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
                          'Stock Movement History — ${widget.stock.productName}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Warehouse: ${widget.stock.warehouseName}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (state.isLoadingHistory)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'No movement history recorded for this item.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final m = list[i];
                      final isInc = m.type.toLowerCase().contains('increase') ||
                          m.type.toLowerCase().contains('in');
                      return ListTile(
                        dense: true,
                        title: Text(
                          '${m.type.toUpperCase()} (${isInc ? '+' : '-'}${m.quantity})',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isInc
                                ? const Color(0xFF15803D)
                                : const Color(0xFFDC2626),
                          ),
                        ),
                        subtitle: Text(
                          m.reason.isNotEmpty ? m.reason : 'Stock adjustment',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: Text(
                          formatDisplayDate(m.createdAt),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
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
  }
}

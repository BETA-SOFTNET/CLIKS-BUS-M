import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../simple_billing/models/simple_billing_models.dart';
import '../simple_billing/providers/simple_billing_provider.dart';
import '../widgets/pos_barcode_scanner_dialog.dart';

class SimpleBillingPage extends ConsumerStatefulWidget {
  const SimpleBillingPage({super.key});

  @override
  ConsumerState<SimpleBillingPage> createState() => _SimpleBillingPageState();
}

class _SimpleBillingPageState extends ConsumerState<SimpleBillingPage> {
  final TextEditingController _productSearchCtrl = TextEditingController();
  final TextEditingController _customerSearchCtrl = TextEditingController();
  final TextEditingController _recordsSearchCtrl = TextEditingController();

  bool _showRecordsView = false;
  bool _showCustomerDropdown = false;
  bool _showProductSearchResults = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(simpleBillingProvider.notifier).initializeIfNeeded();
      }
    });
  }

  @override
  void dispose() {
    _productSearchCtrl.dispose();
    _customerSearchCtrl.dispose();
    _recordsSearchCtrl.dispose();
    super.dispose();
  }

  String _formatInr(double value) {
    final neg = value < 0;
    final abs = value.abs();
    final parts = abs.toStringAsFixed(2).split('.');
    var whole = parts[0];
    final dec = '.${parts[1]}';
    if (whole.length > 3) {
      final last3 = whole.substring(whole.length - 3);
      final rest = whole.substring(0, whole.length - 3);
      final buf = StringBuffer();
      for (int i = 0; i < rest.length; i++) {
        buf.write(rest[i]);
        final rem = rest.length - 1 - i;
        if (rem > 0 && rem % 2 == 0) buf.write(',');
      }
      whole = '${buf.toString()},$last3';
    }
    return '${neg ? '-' : ''}$whole$dec';
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? const Color(0xFFDC2626) : const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
        width: 400,
      ),
    );
  }

  Future<void> _confirmAndClearCart() async {
    final state = ref.read(simpleBillingProvider);
    if (state.cart.isEmpty) {
      _showSnack('Cart is already empty.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Active Cart?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: const Text('This will clear all items in the current bill without deleting held bills or past records.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
            child: const Text('Clear Cart'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(simpleBillingProvider.notifier).clearCart();
        _showSnack('Active cart cleared.');
      } catch (e) {
        _showSnack('Failed to clear cart: $e', isError: true);
      }
    }
  }

  Future<void> _openHoldCartDialog() async {
    final state = ref.read(simpleBillingProvider);
    if (state.cart.isEmpty) {
      if (state.heldCarts.isNotEmpty) {
        _openHeldBillsModal();
      } else {
        _showSnack('Add items to cart before placing on hold.', isError: true);
      }
      return;
    }
    final labelCtrl = TextEditingController(text: 'Held Bill #${state.heldCarts.length + 1}');
    bool isSaving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Hold Current Bill', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          content: TextField(
            controller: labelCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Held Bill Label',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      setDialogState(() => isSaving = true);
                      try {
                        await ref.read(simpleBillingProvider.notifier).holdCurrentCart(
                              label: labelCtrl.text.trim(),
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        _showSnack('Bill saved to Held Bills.');
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        _showSnack('Failed to hold bill: $e', isError: true);
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
              child: Text(isSaving ? 'Saving...' : 'Hold Bill'),
            ),
          ],
        ),
      ),
    );
  }

  void _openHeldBillsModal() {
    ref.read(simpleBillingProvider.notifier).loadHeldCarts();
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final state = ref.watch(simpleBillingProvider);
          final heldList = state.heldCarts;
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540, maxHeight: 520),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(LucideIcons.pause, size: 16, color: Color(0xFF334155)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Held Bills (${heldList.length})',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                              ),
                              const Text(
                                'Draft bills put on hold. Click Restore to resume billing.',
                                style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        ),
                        if (heldList.isNotEmpty)
                          InkWell(
                            onTap: () async {
                              final ok = await showDialog<bool>(
                                context: ctx,
                                builder: (c) => AlertDialog(
                                  title: const Text('Clear All Held Bills?'),
                                  content: const Text('All held bills will be permanently removed.'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
                                    ElevatedButton(
                                      onPressed: () => Navigator.of(c).pop(true),
                                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
                                      child: const Text('Clear All'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await ref.read(simpleBillingProvider.notifier).clearAllHeldCarts();
                              }
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFFECACA)),
                              ),
                              child: const Text(
                                'Clear All',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => Navigator.of(ctx).pop(),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle),
                            child: const Icon(LucideIcons.x, size: 14, color: Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (heldList.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: Text('No held bills found.', style: TextStyle(color: Color(0xFF94A3B8))),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: heldList.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (_, idx) {
                            final held = heldList[idx];
                            final dt = held.createdAt;
                            final hr12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
                            final ampm = dt.hour >= 12 ? 'pm' : 'am';
                            final timeStr =
                                '${hr12.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
                            final itemNames = held.items.map((e) => e.name).where((n) => n.isNotEmpty).take(2).join(', ');
                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                held.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF1F5F9),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(timeStr, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${held.totalQty} items${itemNames.isNotEmpty ? ' ($itemNames)' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '₹${_formatInr(held.totalAmount)}',
                                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  ElevatedButton.icon(
                                    onPressed: () async {
                                      if (state.cart.isNotEmpty) {
                                        final replace = await showDialog<bool>(
                                          context: ctx,
                                          builder: (c) => AlertDialog(
                                            title: const Text('Replace Active Cart?'),
                                            content: const Text('Your active cart has items. Restoring this held bill will replace the active cart.'),
                                            actions: [
                                              TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
                                              ElevatedButton(
                                                onPressed: () => Navigator.of(c).pop(true),
                                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
                                                child: const Text('Restore'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (replace != true) return;
                                      }
                                      await ref.read(simpleBillingProvider.notifier).restoreHeldCart(held);
                                      if (ctx.mounted) Navigator.of(ctx).pop();
                                      _showSnack('Restored "${held.label}".');
                                    },
                                    icon: const Icon(LucideIcons.play, size: 12),
                                    label: const Text('Restore', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF166534),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () async {
                                      await ref.read(simpleBillingProvider.notifier).deleteHeldCart(held.id);
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF2F2),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFFFECACA)),
                                      ),
                                      child: const Icon(LucideIcons.trash2, size: 14, color: Color(0xFFEF4444)),
                                    ),
                                  ),
                                ],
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
      ),
    );
  }

  void _openCustomItemModal() {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final unitCtrl = TextEditingController(text: 'PCS');
    final rateCtrl = TextEditingController();
    double gstRate = 18.0;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('Add Custom Item', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(LucideIcons.x, size: 17, color: Color(0xFF64748B)),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Item Name *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Quantity *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: unitCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Unit',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: rateCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Rate (₹) *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<double>(
                          initialValue: gstRate,
                          decoration: const InputDecoration(
                            labelText: 'GST %',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [0.0, 5.0, 12.0, 18.0, 28.0]
                              .map((g) => DropdownMenuItem(value: g, child: Text('${g.toInt()}% GST')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setDialogState(() => gstRate = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: () {
                          final name = nameCtrl.text.trim();
                          final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                          final rate = double.tryParse(rateCtrl.text.trim()) ?? -1;
                          if (name.isEmpty || qty <= 0 || rate < 0) {
                            _showSnack('Enter valid item name, quantity (>0), and rate.', isError: true);
                            return;
                          }
                          ref.read(simpleBillingProvider.notifier).addCustomItem(
                                name: name,
                                qty: qty,
                                rate: rate,
                                gstRate: gstRate,
                                unit: unitCtrl.text.trim(),
                              );
                          Navigator.of(ctx).pop();
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
                        child: const Text('Add to Bill'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openBarcodeScanModal() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => PosBarcodeScannerDialog(
        onCodeScanned: (code) async {
          final match = await ref
              .read(simpleBillingProvider.notifier)
              .findByBarcodeOrQuery(code);
          if (!mounted) return;
          if (match == null) {
            _showSnack('No product found for "${code.trim()}".', isError: true);
          } else {
            final err = ref.read(simpleBillingProvider.notifier).addProductToCart(match);
            _showSnack(err ?? 'Added "${match.name}" to bill.', isError: err != null);
          }
        },
      ),
    );
  }

  Future<void> _handleSaveAndPrint() async {
    try {
      final created = await ref.read(simpleBillingProvider.notifier).submitBill();
      if (!mounted) return;
      _openReceiptPreview(created);
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Bad state: ', ''), isError: true);
    }
  }

  void _openReceiptPreview(SimpleBillingRecordModel record) {
    final dt = record.billDate;
    final dateStr =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(color: Color(0xFFECFDF5), shape: BoxShape.circle),
                  child: const Icon(LucideIcons.checkCircle2, color: Color(0xFF059669), size: 26),
                ),
                const SizedBox(height: 10),
                const Text('Simple Bill Saved', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                const SizedBox(height: 4),
                Text('Bill #${record.billNo}  ·  $dateStr', style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _receiptMetaRow('Customer', record.customerName),
                      const SizedBox(height: 4),
                      _receiptMetaRow('Payment Mode', record.paymentMode),
                      const Divider(height: 16),
                      ...record.items.map(
                        (it) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${it.name} (${it.qty} ${it.unit})',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Text('₹${_formatInr(it.lineTotal)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 16),
                      _receiptMetaRow('Subtotal', '₹${_formatInr(record.subtotal)}'),
                      const SizedBox(height: 4),
                      _receiptMetaRow('Tax (GST)', '₹${_formatInr(record.taxTotal)}'),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Grand Total', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                          Text('₹${_formatInr(record.grandTotal)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF059669))),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Close'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _showSnack('Receipt #${record.billNo} prepared for printing.');
                        },
                        icon: const Icon(LucideIcons.printer, size: 15),
                        label: const Text('Print Receipt'),
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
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

  Widget _receiptMetaRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(simpleBillingProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F4),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 900;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(state),
                const SizedBox(height: 16),
                if (_showRecordsView)
                  _buildRecordsView(state)
                else
                  _buildMainBillingWorkspace(state, isCompact),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(SimpleBillingState state) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.sparkles, size: 11, color: Color(0xFF16A34A)),
                  SizedBox(width: 4),
                  Text(
                    'Quick Counter',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Simple Billing',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF0F172A), letterSpacing: -0.4),
            ),
            const SizedBox(height: 2),
            const Text(
              'Quick-pick products, enter quantities, and generate customer receipts in seconds.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _pillActionButton(
              icon: LucideIcons.pauseCircle,
              label: 'Held Bills (${state.heldCarts.length})',
              bg: const Color(0xFFFEF3C7),
              border: const Color(0xFFFDE68A),
              fg: const Color(0xFF92400E),
              onTap: _openHeldBillsModal,
            ),
            _pillActionButton(
              icon: LucideIcons.pauseCircle,
              label: 'Hold Cart',
              bg: const Color(0xFFECFDF5),
              border: const Color(0xFFA7F3D0),
              fg: const Color(0xFF047857),
              onTap: _openHoldCartDialog,
            ),
            _pillActionButton(
              icon: LucideIcons.rotateCcw,
              label: 'Clear Cart',
              bg: const Color(0xFFFEF2F2),
              border: const Color(0xFFFECACA),
              fg: const Color(0xFFDC2626),
              onTap: _confirmAndClearCart,
            ),
            InkWell(
              onTap: () {
                setState(() => _showRecordsView = !_showRecordsView);
                if (_showRecordsView) {
                  ref.read(simpleBillingProvider.notifier).loadRecords();
                }
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _showRecordsView ? const Color(0xFF166534) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _showRecordsView ? const Color(0xFF166534) : const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _showRecordsView ? LucideIcons.plusCircle : LucideIcons.receiptText,
                      size: 14,
                      color: _showRecordsView ? Colors.white : const Color(0xFF334155),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _showRecordsView ? 'Create New Bill' : 'Past Records',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _showRecordsView ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    if (!_showRecordsView) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${state.records.length}',
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(LucideIcons.arrowRight, size: 13, color: Color(0xFF64748B)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _pillActionButton({
    required IconData icon,
    required String label,
    required Color bg,
    required Color border,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
          ],
        ),
      ),
    );
  }

  Widget _buildMainBillingWorkspace(SimpleBillingState state, bool isCompact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCustomerAndPaymentCard(state, isCompact),
        const SizedBox(height: 14),
        _buildAddProductsAndScanCard(state),
        const SizedBox(height: 14),
        _buildItemsInBillCard(state),
        const SizedBox(height: 14),
        _buildDarkGreenCheckoutBar(state),
      ],
    );
  }

  Widget _buildCustomerAndPaymentCard(SimpleBillingState state, bool isCompact) {
    final custQuery = _customerSearchCtrl.text.trim().toLowerCase();
    final filteredCustomers = state.customers.where((c) {
      if (custQuery.isEmpty) return true;
      return c.name.toLowerCase().contains(custQuery) ||
          c.phone.toLowerCase().contains(custQuery);
    }).toList();

    final customerField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.user, size: 12, color: Color(0xFF64748B)),
                SizedBox(width: 5),
                Text('CUSTOMER (OPTIONAL)', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
              ],
            ),
            Text('DEFAULT WALK-IN', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF16A34A), letterSpacing: 0.3)),
          ],
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () => setState(() => _showCustomerDropdown = !_showCustomerDropdown),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    state.selectedCustomer?.name ?? 'Walk-in Customer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                  ),
                ),
                if (state.selectedCustomer != null)
                  InkWell(
                    onTap: () {
                      ref.read(simpleBillingProvider.notifier).selectCustomer(null);
                      _customerSearchCtrl.clear();
                    },
                    child: const Padding(
                      padding: EdgeInsets.only(right: 6),
                      child: Icon(LucideIcons.x, size: 14, color: Color(0xFF94A3B8)),
                    ),
                  ),
                Icon(
                  _showCustomerDropdown ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                  size: 15,
                  color: const Color(0xFF64748B),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final billNoField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.hash, size: 12, color: Color(0xFF16A34A)),
            SizedBox(width: 5),
            Text('BILL NO.', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 42,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Text(
            state.activeBillNo ?? 'Server Generated',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
        ),
      ],
    );

    final paymentField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('PAYMENT METHOD', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _paymentOptionTile(state, 'Cash', 'Cash', LucideIcons.banknote),
            _paymentOptionTile(state, 'UPI / QR', 'UPI', LucideIcons.qrCode),
            _paymentOptionTile(state, 'Card', 'Card', LucideIcons.creditCard),
            _paymentOptionTile(state, 'Pay Later', 'Pay Later', LucideIcons.clock, isAmber: true),
          ],
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCompact)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                customerField,
                const SizedBox(height: 12),
                billNoField,
                const SizedBox(height: 12),
                paymentField,
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: customerField),
                const SizedBox(width: 14),
                Expanded(flex: 3, child: billNoField),
                const SizedBox(width: 14),
                Expanded(flex: 4, child: paymentField),
              ],
            ),
          if (_showCustomerDropdown) ...[
            const SizedBox(height: 10),
            Container(
              constraints: const BoxConstraints(maxHeight: 220),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: TextField(
                      controller: _customerSearchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search customer by name or phone...',
                        prefixIcon: const Icon(LucideIcons.search, size: 15),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        isDense: true,
                      ),
                    ),
                  ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        ListTile(
                          dense: true,
                          leading: const Icon(LucideIcons.userCheck, size: 15, color: Color(0xFF16A34A)),
                          title: const Text('Walk-in Customer (Default)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          onTap: () {
                            ref.read(simpleBillingProvider.notifier).selectCustomer(null);
                            setState(() {
                              _showCustomerDropdown = false;
                              _customerSearchCtrl.clear();
                            });
                          },
                        ),
                        const Divider(height: 1),
                        if (filteredCustomers.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(14),
                            child: Text('No matching customers found.', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                          )
                        else
                          ...filteredCustomers.map(
                            (c) => ListTile(
                              dense: true,
                              title: Text(c.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              subtitle: c.phone.isNotEmpty ? Text(c.phone, style: const TextStyle(fontSize: 11)) : null,
                              onTap: () {
                                ref.read(simpleBillingProvider.notifier).selectCustomer(c);
                                setState(() {
                                  _showCustomerDropdown = false;
                                  _customerSearchCtrl.clear();
                                });
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _paymentOptionTile(
    SimpleBillingState state,
    String label,
    String modeValue,
    IconData icon, {
    bool isAmber = false,
  }) {
    final active = state.paymentMode == modeValue;
    final bg = active
        ? (isAmber ? const Color(0xFFFEF3C7) : const Color(0xFFECFDF5))
        : Colors.white;
    final border = active
        ? (isAmber ? const Color(0xFFF59E0B) : const Color(0xFF16A34A))
        : const Color(0xFFE2E8F0);
    final fg = active
        ? (isAmber ? const Color(0xFFB45309) : const Color(0xFF15803D))
        : const Color(0xFF475569);

    return InkWell(
      onTap: () => ref.read(simpleBillingProvider.notifier).setPaymentMode(modeValue),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border, width: active ? 1.4 : 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
          ],
        ),
      ),
    );
  }

  Widget _buildAddProductsAndScanCard(SimpleBillingState state) {
    final popular = state.popularProducts;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(LucideIcons.shoppingBag, size: 16, color: Color(0xFF16A34A)),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Add Products & Scan', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                    Text('Search catalog, scan barcode/QR, or enter a custom item', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${state.totalProductsCount} items in catalog',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF15803D)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, box) {
              final narrow = box.maxWidth < 620;
              final searchField = TextField(
                controller: _productSearchCtrl,
                onTap: () => setState(() => _showProductSearchResults = true),
                onChanged: (v) {
                  setState(() => _showProductSearchResults = v.trim().isNotEmpty);
                  ref.read(simpleBillingProvider.notifier).debouncedSearchProducts(v);
                },
                decoration: InputDecoration(
                  hintText: 'Type product name, SKU or barcode to search & add...',
                  hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                  prefixIcon: const Icon(LucideIcons.search, size: 16, color: Color(0xFF94A3B8)),
                  suffixIcon: _productSearchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(LucideIcons.x, size: 14),
                          onPressed: () {
                            _productSearchCtrl.clear();
                            setState(() => _showProductSearchResults = false);
                            ref.read(simpleBillingProvider.notifier).loadProducts();
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  isDense: true,
                ),
              );

              final scanBtn = ElevatedButton.icon(
                onPressed: _openBarcodeScanModal,
                icon: const Icon(LucideIcons.camera, size: 15),
                label: const Text('Scan Barcode', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              );

              final customBtn = OutlinedButton.icon(
                onPressed: _openCustomItemModal,
                icon: const Icon(LucideIcons.plus, size: 15, color: Color(0xFF0F172A)),
                label: const Text('Custom Item', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              );

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchField,
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [scanBtn, customBtn]),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: 10),
                  scanBtn,
                  const SizedBox(width: 8),
                  customBtn,
                ],
              );
            },
          ),
          if (state.catalogError != null && state.products.isEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  const Icon(LucideIcons.alertCircle, size: 15, color: Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(state.catalogError!, style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B)))),
                  TextButton(
                    onPressed: () => ref.read(simpleBillingProvider.notifier).loadProducts(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ],
          if (_showProductSearchResults && _productSearchCtrl.text.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              constraints: const BoxConstraints(maxHeight: 220),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: state.isLoadingCatalog
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF16A34A))),
                    )
                  : state.products.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: Text('No matching products found.', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)))),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: state.products.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final p = state.products[idx];
                            return ListTile(
                              dense: true,
                              title: Text(p.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                'Stock: ${p.stockQuantity} ${p.unit}  ·  GST ${p.gstRate.toStringAsFixed(0)}%',
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: Text(
                                '₹${_formatInr(p.sellingPrice)}',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF15803D)),
                              ),
                              onTap: () {
                                final err = ref.read(simpleBillingProvider.notifier).addProductToCart(p);
                                if (err != null) {
                                  _showSnack(err, isError: true);
                                } else {
                                  _productSearchCtrl.clear();
                                  setState(() => _showProductSearchResults = false);
                                }
                              },
                            );
                          },
                        ),
            ),
          ],
          if (popular.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.tag, size: 12, color: Color(0xFF94A3B8)),
                    SizedBox(width: 4),
                    Text('POPULAR:', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B))),
                  ],
                ),
                ...popular.map((p) {
                  return InkWell(
                    onTap: () {
                      final err = ref.read(simpleBillingProvider.notifier).addProductToCart(p);
                      if (err != null) _showSnack(err, isError: true);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Text(
                          '+ ${p.name} ₹${p.sellingPrice.toStringAsFixed(p.sellingPrice % 1 == 0 ? 0 : 2)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D)),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemsInBillCard(SimpleBillingState state) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Icon(LucideIcons.receiptText, size: 14, color: Color(0xFF16A34A)),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Items in Bill (${state.cart.length})',
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _pillActionButton(
                    icon: LucideIcons.pauseCircle,
                    label: 'Held (${state.heldCarts.length})',
                    bg: const Color(0xFFFEF3C7),
                    border: const Color(0xFFFDE68A),
                    fg: const Color(0xFF92400E),
                    onTap: _openHeldBillsModal,
                  ),
                  _pillActionButton(
                    icon: LucideIcons.pauseCircle,
                    label: 'Hold Cart',
                    bg: const Color(0xFFECFDF5),
                    border: const Color(0xFFA7F3D0),
                    fg: const Color(0xFF047857),
                    onTap: _openHoldCartDialog,
                  ),
                  _pillActionButton(
                    icon: LucideIcons.trash2,
                    label: 'Clear Cart',
                    bg: const Color(0xFFFEF2F2),
                    border: const Color(0xFFFECACA),
                    fg: const Color(0xFFDC2626),
                    onTap: _confirmAndClearCart,
                  ),
                  _pillActionButton(
                    icon: LucideIcons.plus,
                    label: 'Add Row',
                    bg: Colors.white,
                    border: const Color(0xFFE2E8F0),
                    fg: const Color(0xFF0F172A),
                    onTap: _openCustomItemModal,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 10),
          // Table column header matching reference screenshots
          const Row(
            children: [
              Expanded(
                flex: 5,
                child: Text('ITEM DESCRIPTION', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
              ),
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'RATE (₹)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4),
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(LucideIcons.lock, size: 10, color: Color(0xFFD97706)),
                    SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        'MAIN RATE AUTHORITY',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF16A34A)),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Center(
                  child: Text('QUANTITY / WEIGHT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text('TOTAL (₹)', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
                ),
              ),
              SizedBox(width: 36),
            ],
          ),
          const SizedBox(height: 10),
          if (state.cart.isEmpty)
            // Placeholder row matching Images 1, 2, 5
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: InkWell(
                    onTap: _openCustomItemModal,
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Text(
                        'Product Name (e.g. Toor Dal / Basmati Rice)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('₹  0.00', style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
                        Icon(LucideIcons.lock, size: 12, color: Color(0xFFD97706)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _qtySquareBtn(LucideIcons.minus, null),
                      const SizedBox(width: 6),
                      Container(
                        width: 44,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Text('1', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                      ),
                      const SizedBox(width: 6),
                      _qtySquareBtn(LucideIcons.plus, null),
                    ],
                  ),
                ),
                const Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text('₹0.00', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  ),
                ),
                const SizedBox(width: 10),
                const SizedBox(
                  width: 26,
                  child: Icon(LucideIcons.trash2, size: 15, color: Color(0xFFCBD5E1)),
                ),
              ],
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: state.cart.length,
              separatorBuilder: (_, _) => const Divider(height: 14, color: Color(0xFFF1F5F9)),
              itemBuilder: (_, idx) {
                final item = state.cart[idx];
                return Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                  ),
                                ),
                                if (item.isCustom) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(color: const Color(0xFFEDE9FE), borderRadius: BorderRadius.circular(4)),
                                    child: const Text('Custom', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF6D28D9))),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              'GST ${item.gstRate.toStringAsFixed(0)}%  ·  ${item.unit}',
                              style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                '₹ ${_formatInr(item.rate)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                              ),
                            ),
                            const Icon(LucideIcons.lock, size: 12, color: Color(0xFFD97706)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _qtySquareBtn(LucideIcons.minus, () {
                            final err = ref.read(simpleBillingProvider.notifier).updateItemQty(idx, item.qty - 1);
                            if (err != null) _showSnack(err, isError: true);
                          }),
                          const SizedBox(width: 6),
                          Container(
                            width: 44,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text('${item.qty}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 6),
                          _qtySquareBtn(LucideIcons.plus, () {
                            final err = ref.read(simpleBillingProvider.notifier).updateItemQty(idx, item.qty + 1);
                            if (err != null) _showSnack(err, isError: true);
                          }),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '₹${_formatInr(item.lineTotal)}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 26,
                      child: InkWell(
                        onTap: () => ref.read(simpleBillingProvider.notifier).removeItem(idx),
                        child: const Icon(LucideIcons.trash2, size: 15, color: Color(0xFFEF4444)),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _qtySquareBtn(IconData icon, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Icon(icon, size: 13, color: onTap == null ? const Color(0xFF94A3B8) : const Color(0xFF334155)),
      ),
    );
  }

  Widget _buildDarkGreenCheckoutBar(SimpleBillingState state) {
    final paymentLabel = state.paymentMode == 'Pay Later' ? 'Credit' : state.paymentMode;
    final hasItems = state.cart.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF135029),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Wrap(
        spacing: 24,
        runSpacing: 14,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 28,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('TOTAL ITEMS', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFFA7F3D0), letterSpacing: 0.5)),
                  const SizedBox(height: 2),
                  Text(
                    '${state.totalItemsQty} units (${state.cart.length} products)',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('PAYMENT BY', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFFA7F3D0), letterSpacing: 0.5)),
                  const SizedBox(height: 2),
                  Text(
                    paymentLabel,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('GRAND TOTAL', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFFA7F3D0), letterSpacing: 0.5)),
                  const SizedBox(height: 2),
                  Text(
                    '₹${_formatInr(state.grandTotal)}',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.4),
                  ),
                ],
              ),
            ],
          ),
          ElevatedButton.icon(
            onPressed: (!hasItems || state.isSubmitting) ? null : _handleSaveAndPrint,
            icon: const Icon(LucideIcons.checkCircle2, size: 16),
            label: Text(
              state.isSubmitting ? 'Saving Bill...' : 'Save & Print Bill',
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: hasItems ? const Color(0xFF16A34A) : const Color(0xFF4B7C5C),
              disabledBackgroundColor: const Color(0xFF4B7C5C),
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white70,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordsView(SimpleBillingState state) {
    final summary = state.summary;
    final q = _recordsSearchCtrl.text.trim().toLowerCase();
    final filtered = state.records.where((r) {
      if (q.isEmpty) return true;
      return r.billNo.toLowerCase().contains(q) ||
          r.customerName.toLowerCase().contains(q) ||
          r.items.any((i) => i.name.toLowerCase().contains(q));
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            _kpiCard('Total Bills Issued', '${summary.totalBills}', LucideIcons.receipt),
            _kpiCard('Total Items Sold', '${summary.totalItemsSold}', LucideIcons.package),
            _kpiCard('Total Billing Revenue', '₹${_formatInr(summary.totalBillingRevenue)}', LucideIcons.indianRupee),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _recordsSearchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search by customer name, bill ID, or product...',
                        prefixIcon: const Icon(LucideIcons.search, size: 16),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () => ref.read(simpleBillingProvider.notifier).loadRecords(search: _recordsSearchCtrl.text.trim()),
                    icon: const Icon(LucideIcons.refreshCw, size: 14),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (state.isLoadingRecords && state.records.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator(color: Color(0xFF059669))),
                )
              else if (state.recordsError != null && state.records.isEmpty)
                Center(
                  child: Column(
                    children: [
                      Text(state.recordsError!, style: const TextStyle(color: Color(0xFFDC2626))),
                      TextButton(
                        onPressed: () => ref.read(simpleBillingProvider.notifier).loadRecords(),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(
                    child: Text('No billing records found.', style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8))),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(height: 14),
                  itemBuilder: (_, idx) {
                    final r = filtered[idx];
                    final d = r.billDate;
                    final dtStr = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
                    final prodSummary = r.items.map((i) => '${i.name} (${i.qty})').join(', ');
                    return Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.billNo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                              Text(dtStr, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.customerName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              Text(prodSummary, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Text('${r.totalQty} qty', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                        Expanded(
                          child: Text(r.paymentMode, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF059669))),
                        ),
                        Expanded(
                          child: Text('₹${_formatInr(r.grandTotal)}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () => _openReceiptPreview(r),
                          child: const Text('View / Print', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpiCard(String label, String value, IconData icon) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 18, color: const Color(0xFF059669)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
